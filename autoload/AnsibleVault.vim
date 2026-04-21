" ansible-vault-inline.vim - ansible-vault wrapper to encrypt/decrypt yaml values
" Version:		   1.4
" Original author: Aurélien Rouëné <aurelien.github.arouene@rouene.fr>
" Maintainer:      Sebastian Kulich <sebastian-github@kulich.dev>
"
" This project is a fork based on arouene/vim-ansible-vault
" Modifications and continued development in skblnx/vim-ansible-vault-inline

if exists('g:autoloaded_ansible_vault')
	finish
endif
let g:autoloaded_ansible_vault = 1

" Find nearest ansible.cfg and return vault_password_file
function! s:getVaultPasswordFromCfg()
	let l:cfg = findfile('ansible.cfg', '.;')
	if empty(l:cfg)
		return ''
	endif
	for l:line in readfile(l:cfg)
		if l:line =~? '^\s*vault_password_file\s*='
			let l:path = matchstr(l:line, '=\s*\zs.*')
			if empty(l:path)
				continue
			endif
			let l:resolved = fnamemodify(l:cfg, ':h') . '/' . l:path
			return fnamemodify(l:resolved, ':p')
		endif
	endfor
	return ''
endfunction

" Check if the password file can be found
function! s:checkPasswordFile()
	if !exists('g:ansible_vault_password_file')
		let g:ansible_vault_password_file = ''
	endif

	" Try to auto-detect from ansible.cfg
	if g:ansible_vault_password_file == ''
		let cfg_pwfile = s:getVaultPasswordFromCfg()
		if filereadable(cfg_pwfile)
			let g:ansible_vault_password_file = cfg_pwfile
		endif
	endif

	" Or fall back to env or default
	if g:ansible_vault_password_file == ''
		let pwfile = expand(get(environ(), 'ANSIBLE_VAULT_PASSWORD_FILE', '~/.vault_password'))
		let g:ansible_vault_password_file = pwfile
	endif

	if !filereadable(g:ansible_vault_password_file)
		echomsg 'password file ' . g:ansible_vault_password_file . ' cannot be read'
		return 0
	endif
	return 1
endfunction

" Check if ansible-vault executable exists
function! s:checkAnsibleVault()
	if !executable('ansible-vault')
		echomsg 'ansible-vault not found or not executable'
		return 0
	endif
	return 1
endfunction

" Remove single quotes, double quotes, spaces, tabs
function! s:unquote(string)
	if exists('g:ansible_vault_no_unquote') && g:ansible_vault_no_unquote
		return a:string
	endif
	return trim(a:string, "\t \"'")
endfunction

" Replace a substring without regex
function! s:replace(str, match, sub)
	let pat = '\V'.escape(a:match, '\')
	let sub = escape(a:sub, '&\')
	return substitute(a:str, pat, sub, '')
endfunction

" Get value on current line
function! s:getValue()
	let pos = line('.')
	let line = getline(pos)
	let value = matchstr(line, '\v^\s*[^:]*: \zs(.*)\ze$')
	return [pos, line, value]
endfunction

" Get multiline value (for decrypted, not for encypt currently)
function! s:getMultilineValue(start_pos)
	let lines = []
	let end_pos = a:start_pos
	let bottom_line = line('$')
	let indent = indent(a:start_pos)
	while end_pos <= bottom_line && indent(end_pos) == indent
		let lines += [trim(getline(end_pos))]
		let end_pos += 1
	endwhile
	return [a:start_pos, end_pos - 1, join(lines, "\n")]
endfunction

" Encrypt a value using ansible-vault
function! s:encrypt(value)
	let value = s:unquote(a:value)
	return system('ansible-vault encrypt_string', value)
endfunction

" Decrypt a value using ansible-vault
function! s:decrypt(value)
	let result = system('ansible-vault decrypt', a:value)
	if match(result, '^ERROR! ') != -1
		echomsg result
		return -1
	endif
	return result
endfunction

" Encrypt current line value
function! AnsibleVault#Vault() abort
	if !s:checkPasswordFile() || !s:checkAnsibleVault()
		return
	endif
	let [pos, line, value] = s:getValue()
	if value == ""
		echomsg 'No value to encrypt'
		return
	endif
	if match(value, '!vault') != -1
		return
	endif
	if match(value, '\v^\s+\|\s*$') != -1
		echomsg 'Multiline not supported'
		return
	endif

	let l:view = winsaveview()
	let new_line = s:replace(line, value, s:encrypt(value))
	call append(pos, split(new_line, "\n"))
	normal! dd
	call winrestview(l:view)
endfunction

" Decrypt current line or multiline vault value
function! AnsibleVault#Unvault() abort
	if !s:checkPasswordFile() || !s:checkAnsibleVault()
		return
	endif
	let [pos, line, value] = s:getValue()
	if value == ""
		echomsg 'No value to decrypt'
		return
	endif
	if match(value, '!vault') == -1
		return
	endif

	let [value_begin, value_end, encrypted_value] = s:getMultilineValue(pos+1)
	let decrypted_value = s:decrypt(encrypted_value)
	if decrypted_value != -1
		let l:view = winsaveview()
		let new_lines = split(s:replace(line, value, decrypted_value), "\n")
		call setline(pos, new_lines)
		" delete entire encrypted block
		if value_end >= value_begin
			silent execute value_begin.",".value_end."d"
		endif
		call winrestview(l:view)
	endif
endfunction

" Install public commands
function! AnsibleVault#Init()
	if &modifiable
		command! -buffer AnsibleVault call AnsibleVault#Vault()
		command! -buffer AnsibleUnvault call AnsibleVault#Unvault()
	endif
endfunction

