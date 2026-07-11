run: clean init
	@odin run .

init: 
	@mkdir -p "bin"
	@touch "bin/test.bin"

clean: 
	@rm -rf "bin/test.bin"

echo:
	@xxd db/test.bin

all: run
