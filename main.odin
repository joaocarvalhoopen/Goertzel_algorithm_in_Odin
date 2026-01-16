package main

import "core:fmt"
import "core:math"

import goertzel "./goertzel_algorithm"

main :: proc ( ) {

	fmt.printfln( "\nBegin of test of goertzel algorithm lib ...\n\n" )

	goertzel.test_goertzel()

	fmt.printfln( "\n\n... end of test of goertzel algorithm lib.\n" )
}
