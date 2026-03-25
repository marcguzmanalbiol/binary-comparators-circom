pragma circom 2.0.0;

include "../../node_modules/circomlib/circuits/comparators.circom";

template GreaterThanFixedFieldElement(K) {

    var NUM_BITS = 254;

    signal input t[NUM_BITS];
    signal output r; 

    var Ki;

    signal p[NUM_BITS];
    signal c[NUM_BITS];
    component z[NUM_BITS];

    Ki = (K >> 0) & 1;
    p[0] <== t[0]*(1 - Ki);

    for (var i = 1; i<=NUM_BITS-1; i++) {
        Ki = (K >> i) & 1; // Get the current bit being compared
        z[i] = IsZero();
        z[i].in <== t[i] - Ki; // Compute and constraint zi
        c[i] <== t[i]*(1 - Ki); // Compute and constraint ci
        p[i] <-- (1 - z[i].out)*c[i] + z[i].out*p[i-1]; // Expression (1)
        0 === z[i].out * (p[i-1] - c[i]) - (p[i] - c[i]); // Expression (2)
    }

    r <== p[NUM_BITS-1];

}