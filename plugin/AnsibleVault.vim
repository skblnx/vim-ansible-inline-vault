" ansible-vault-inline.vim - ansible-vault wrapper to encrypt/decrypt yaml values
" Version:		   1.4
" Original author: Aurélien Rouëné <aurelien.github.arouene@rouene.fr>
" Maintainer:      Sebastian Kulich <sebastian-github@kulich.dev>
"
" This project is a fork based on arouene/vim-ansible-vault
" Modifications and continued development in skblnx/vim-ansible-vault-inline

if exists('g:loaded_ansible_vault')
	finish
endif
let g:loaded_ansible_vault = 1

augroup AnsibleVault
	autocmd!
	autocmd FileType yaml
		\ call AnsibleVault#Init()
	autocmd FileType yaml.ansible
		\ call AnsibleVault#Init()
augroup END
