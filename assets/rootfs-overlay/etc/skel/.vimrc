" Personal Vim keybindings and terminal preferences

" Keybindings and key-code timeouts
inoremap jk <Esc>                       " Map 'jk' in Insert mode to exit to Normal mode
set timeoutlen=300                      " Wait 300ms for mapped key sequences (like 'jk')
set ttimeoutlen=10                      " Wait 10ms for terminal key codes (eliminates Esc delay)

" Cursor shape for INSERT (bar) and NORMAL (block) modes in graphical/mux terminals
if &term !=# 'linux' && &term !=# 'dumb'
	let &t_SI = "\e[6 q"                " Steady bar cursor in Insert mode
	let &t_EI = "\e[2 q"                " Steady block cursor in Normal mode
endif
