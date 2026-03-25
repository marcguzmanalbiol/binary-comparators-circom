
pragma circom 2.0.0;

include "../../node_modules/circomlib/circuits/bitify.circom";

template GreaterThanFixedFieldElement(constant) {
    var NUM_BITS = 254;
    var NUM_BITS_HALF = 127;
    var NUM_BITS_HALF_PLUS_ONE = 128;
    var NUM_BITS_ACCUMULATED_VALUE = 135;

    signal input in[NUM_BITS];
    signal output out;

    signal weightedSums[NUM_BITS_HALF];
    signal accumulatedValue;

    var currentConstantLowerBit;
    var currentConstantHigherBit;
    var currentLowerBit;
    var currentHigherBit;

    var partialWeightedSum = 0;

    var negativeWeightFactor = (1 << NUM_BITS_HALF_PLUS_ONE) -1;
    var positiveWeightFactor = 1;
    var exponent = 1;

    for (var i = 0; i < NUM_BITS_HALF; i++) {
        currentConstantLowerBit = (constant >> (i*2)) & 1;
        currentConstantHigherBit = (constant >> (i*2+1)) & 1;
        currentLowerBit = in[i*2];
        currentHigherBit = in[i*2+1];

        if ((currentConstantHigherBit==0)&&(currentConstantLowerBit==0)) {            
            weightedSums[i] <== - negativeWeightFactor*currentHigherBit*currentLowerBit 
            + negativeWeightFactor*currentHigherBit 
            + negativeWeightFactor*currentLowerBit;

        } else if ((currentConstantHigherBit==0)&&(currentConstantLowerBit==1)) {
            weightedSums[i] <== positiveWeightFactor*currentHigherBit*currentLowerBit 
            - positiveWeightFactor*currentLowerBit 
            + negativeWeightFactor*currentHigherBit 
            - positiveWeightFactor*currentHigherBit 
            + positiveWeightFactor;

        } else if ((currentConstantHigherBit==1)&&(currentConstantLowerBit==0)) {
            weightedSums[i] <== negativeWeightFactor*currentHigherBit*currentLowerBit 
            - positiveWeightFactor*currentHigherBit 
            + positiveWeightFactor;

        } else {
            weightedSums[i] <== - positiveWeightFactor*currentHigherBit*currentLowerBit 
            + positiveWeightFactor;

        }

        partialWeightedSum += weightedSums[i];

        negativeWeightFactor -= exponent;
        positiveWeightFactor += exponent;
        exponent *= 2;
    }

    accumulatedValue <== partialWeightedSum;
    component num2bits = Num2Bits(NUM_BITS_ACCUMULATED_VALUE);
    num2bits.in <== accumulatedValue;
    out <== num2bits.out[NUM_BITS_HALF];
}