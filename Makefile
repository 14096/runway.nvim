.PHONY: test helptags

test: 
	nvim --headless -u NONE -i NONE -l tests/run.lua

helptags: 
	nvim --headless -u NONE -i NONE -c 'helptags doc' -c q
