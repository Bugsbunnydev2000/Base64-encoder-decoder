APP=asm64-base64
SRC=src/asm64_base64.asm
BIN=$(APP)

all: $(BIN)

$(BIN): $(SRC)
	nasm -felf64 $(SRC) -o build.o
	ld -o $(BIN) build.o

run-enc: $(BIN)
	echo -n 'hello world' | ./$(BIN) -e

run-dec: $(BIN)
	echo -n 'aGVsbG8gd29ybGQ=' | ./$(BIN) -d

clean:
	rm -f build.o $(BIN)
