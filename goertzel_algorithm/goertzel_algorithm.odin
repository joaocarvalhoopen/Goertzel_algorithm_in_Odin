package goertzel_algorithm

import "core:fmt"
import "core:math"
import "core:math/rand"
import "core:time"

// Result type for the complex DFT bin at the target frequency
Goertzel_Result :: struct {

	re    : f32,
	im    : f32,
	pow   : f32,     // magnitude^2
	k     : i32,
	omega : f32,
}

// Compute the nearest DFT bin index k for frequency f_target.
// k in [ 0, N - 1 ]
goertzel_bin :: proc ( f_target : f32,
	                   fs       : f32,
					   n        : int ) ->
					   i32 {
	// k = round( n * f / fs )
	kf := ( f32( n ) * f_target ) / fs
	return i32( math.floor( kf + 0.5 ) )
}

// Goertzel recurrence and power-only result,
// fast, no trig after setup.
goertzel_power :: proc ( samples  : [ ]f32,
	                     f_target : f32,
						 fs       : f32 ) ->
                         f32 {

	n := len( samples )
	if n <= 0 {

		return 0
	}

	k := goertzel_bin( f_target, fs, n )
	omega := 2.0 * f32( math.PI ) * f32( k ) / f32( n )
	coeff := 2.0 * f32( math.cos( f64( omega ) ) )

	s0 : f32  // s0 current
    s1 : f32  // s1 prev
    s2 : f32  // s2 prev of the prev
	s1 = 0
	s2 = 0

	for x in samples {

		s0 = x + coeff * s1 - s2
		s2 = s1
		s1 = s0
	}

	// | X[ k ] |^2 = s1^2 + s2^2 - coeff * s1 * s2
	return s1 * s1 + s2 * s2 - coeff * s1 * s2
}

// Goertzel that returns the complex bin ( re / im ) plus power.
goertzel_complex :: proc ( samples  : [ ]f32,
	                       f_target : f32,
						   fs       : f32 ) ->
                           Goertzel_Result {

	n   := len( samples )
	res := Goertzel_Result{ }
	if n <= 0 {

		return res
	}

	k     := goertzel_bin( f_target, fs, n )
	omega := 2.0 * f32( math.PI ) * f32( k ) / f32( n )
	coeff := 2.0 * f32( math.cos( f64( omega ) ) )

	s0 : f32  // s0 current
    s1 : f32  // s1 prev
    s2 : f32  // s2 prev of the prev
	s1 = 0
	s2 = 0

	for x in samples {

		s0 = x + coeff * s1 - s2
		s2 = s1
		s1 = s0
	}

	// X[ k ] = s1 - e^{ -j * omega } * s2
	cosw := f32( math.cos( f64( omega ) ) )
	sinw := f32( math.sin( f64( omega ) ) )

	// e^{ -j * omega } = cos( omega ) - j * sin( omega )
	// X = ( s1 - s2 * cosw ) + j * ( s2 * sinw )
	re  := s1 - s2 * cosw
	im  := s2 * sinw
	pow := re * re + im * im

	res.re    = re
	res.im    = im
	res.pow   = pow
	res.k     = k
	res.omega = omega
	return res
}

// Generate a sine tone at freq with amplitude, plus optional white noise.
gen_tone :: proc ( buf       : [ ]f32,
	               freq      : f32,
				   fs        : f32,
				   amp       : f32,
				   noise_amp : f32 ) {

	n := len( buf )
	if n <= 0 {

		return
	}

	phase_inc := 2.0 * f32( math.PI ) * freq / fs
	phase : f32 = 0

	for i in 0 ..< n {

		v := amp * f32( math.sin( f64( phase ) ) )

		// Noise in [ -1, 1 ]
		if noise_amp != 0 {

			n := ( rand.float32( ) * 2.0 - 1.0 ) * noise_amp
			v += n
		}

		buf[ i ] = v
		phase   += phase_inc
		if phase > 2.0 * f32( math.PI ) {

			phase -= 2.0 * f32( math.PI )
		}
	}
}

print_power_check :: proc ( label   : string,
	                        f       : f32,
							fs      : f32,
						    samples : [ ]f32 ) {

	res_c := goertzel_complex( samples, f, fs )
	p_pow := goertzel_power( samples, f, fs )

	diff     := p_pow - res_c.pow
	abs_diff := f32( math.abs( f64( diff ) ) )

	// Relative diff can blow up if power is near 0,
	// we have to guard against that case.
	rel_diff : f32 = 0
	if res_c.pow > 1e-12 {

		rel_diff = abs_diff / res_c.pow
	}

	fmt.printfln( "%s  f = %f Hz  k = %d", label,  f,  res_c.k )
	fmt.printfln( "  complex.pow = %f", res_c.pow )
	fmt.printfln( "  power_only  = %f", p_pow )
	fmt.printfln( "  abs_diff    = %.7f", abs_diff )
	fmt.printfln( "  rel_diff    = %.7f", rel_diff )
}

test_goertzel :: proc ( ) {

	// Note: DTMF are the Dial Tone Multi Frequency,
	//       that is the "ti to tu sounds" that the
	//       old home phones did.

	// Parameters
	fs     : f32 = 8000.0
	n      := 400           // 50 ms at 8 kHz
	target : f32 = 697.0    // DTMF low group
	other  : f32 = 770.0    // another nearby DTMF tone
	noise  : f32 = 0.05

	// Seed RNG for noise
	rand.reset_u64( u64( time.to_unix_nanoseconds( time.now( ) ) ) )

	samples := make( [ ]f32, n )

	// Generate a signal that contains the target tone in a strong way,
	// plus a weaker other tone and some noise.
	gen_tone( samples, target, fs, 1.0, noise )

	// Add a second tone, smaller amplitude, on top
	tmp := make( [ ]f32, n )
	gen_tone( tmp, other, fs, 0.35, 0.0 )
	for i in 0 ..< n {

		samples[ i ] += tmp[ i ]
	}

	fmt.printfln( "Goertzel test ( n = %v, fs = %v Hz )", n, fs )
	fmt.printfln( "Signal : target = %v Hz ( amp = 1.0 ), other = %v Hz ( amp = 0.35 ), noise_amp = %v",
		          target, other,  noise )
	fmt.println( "" )

	// Test / compare goertzel_power( ) vs goertzel_complex( ).pow
	fmt.println( "Power-only check ( goertzel_power vs goertzel_complex.pow ):" )
	print_power_check( "\nTarget :", target, fs, samples )
	print_power_check( "\nOther : ", other,  fs, samples )
	print_power_check( "\nFar :   ", 1000.0, fs, samples )

	// Simple strongest tone check using power-only outputs
	p_t := goertzel_power( samples, target, fs )
	p_o := goertzel_power( samples, other,  fs )
	p_f := goertzel_power( samples, 1000.0, fs )

	fmt.println( "" )

	if p_t > p_o && p_t > p_f {

		fmt.printfln( "Detected strongest tone near : %v Hz ( power-only )", target )
	} else if p_o > p_f {

		fmt.printfln( "Detected strongest tone near : %v Hz ( power-only )", other )
	} else {

		fmt.println( "Detected strongest tone near : 1000 Hz ( power-only )" )
	}
}
