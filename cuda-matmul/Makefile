NVCC ?= nvcc
CFLAGS = -O3

matmul: src/matmul.cu
	$(NVCC) $(CFLAGS) -o $@ $<

run: matmul
	./matmul 1024

clean:
	rm -f matmul
