#!/bin/bash

nasm -fmacho64 heatc_multi.asm -o heatc_multi.o
xcrun clang -arch x86_64 -Wl,-w heatc_multi.o -o heatc_multi