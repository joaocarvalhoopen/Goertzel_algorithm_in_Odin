all:
	odin build . -out:test_goertzel.exe -o:speed

clean:
	rm -f ./test_goertzel.exe

run:
	./test_goertzel.exe
