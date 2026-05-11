# Circom Comparator Circuits

This repository contains the implementation and benchmarking tools described in the following article:

> **"Optimized Verification of Binary Number Comparison Using Rank-1 Constraint Systems"**
> *Mathematics*, 13(24), 3959. MDPI, 2025.
> https://www.mdpi.com/2227-7390/13/24/3959

## Abstract

This article presents an optimized method for verifying the comparison of two binary numbers using the rank-1 constraint system (R1CS) representation, a standard framework for verifiable computation systems. In particular, we analyze different strategies for implementing strict comparisons of the form *t > K*, where K is a known constant and t is an integer input to the comparison. We first analyze a lexicographic approach that, although conceptually straightforward, results in a large number of constraints due to its branching logic. To address this inefficiency, we introduce a weighted-accumulation method that computes an accumulator whose sign determines the comparison outcome. By assigning position-dependent weights to bit pairs and formulating the computation through degree-2 constraints, this method eliminates branching and significantly reduces the total number of constraints. In order to validate our designs, we implemented the described comparison algorithms in an R1CS compiler called circom, allowing us to generate and analyze the corresponding R1CS constraint systems in practice. Overall, the presented design not only ensures correctness but also demonstrates how careful exploitation of the R1CS structure can lead to efficient constraint settings.

**Keywords:** verifiable computation; rank-1 constraint system; binary comparison; constraint optimization

**MSC:** 94A60; 11T71; 68Q05

## Funding

This initiative is carried out within the framework of funds from the Recovery, Transformation, and Resilience Plan, financed by the European Union (Next Generation), the project of the Government of Spain that outlines the roadmap for the modernization of the Spanish economy, the recovery of economic growth, and job creation, for the solid, inclusive, and resilient economic reconstruction after the COVID-19 crisis, and to address the challenges of the next decade.

![Logos](./logos.jpg)