run: clean init
	@odin run .

init: 
	@touch "db/test.bin"

clean: 
	@rm -rf "db/test.bin"

echo:
	@xxd db/test.bin

all: run
