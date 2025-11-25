# Directionality
This is the folder containing the experiments pertaining to directionality.

To summarize what directionality is, it appears that many of the graphs which
are exceptionally expensive to pathfind on have a highly directional pattern.
In particular, these graphs tend to contain points clustered near the source
node.

## Reproducing Directionality Findings
In order to reproduce the directionality data, we need to first run
`benchmarks/run_benchmarks` comparing `prefix_bounding` and
`prefix_bounding_reversed`.

Then, with your generated `.tar` file, use
`directionality/generate_directionality_stats.jl` to generate the directionality
statistics for each seed.
This script generates a table with the following columns:
- seed: a 64-bit signed integer that is the seed for the graph. The
  [StableRNG algorithm](https://github.com/JuliaRandom/StableRNGs.jl)
  is used for the RNG.
- num_repeaters: a non-negative integer counting the number of repeaters (not
  including end nodes) in the graph.
- forward_complexity: a non-negative integer counting the number of function
  calls when `prefix_bounding` is run on the seed and number of repeaters.
- reverse_complexity: a non-negative integer counting the number of function
  calls when `prefix_bounding_reversed` is run on the seed and number of
  repeaters.
- best_direction: equal to 0 if both directions took an equal number of function
  calls, -1 if the reverse direction took fewer function calls, and 1 if the
  forward direction took fewer function calls
- difference: the absolute difference between `forward_complexity` and
  `reverse_complexity`.
- min_complexity: the minimum of `forward_complexity` and `reverse_complexity`.
Below is an example:
```bash
./directionality/generate_directionality_stats.jl -i output/my_data.tar
```
This generates the file `output/directionality_stats.csv`.

To generate a scatterplot comparing `forward_complexity` and
`reverse_complexity`, use the following command:
```bash
./benchmark/generate_scatterplot.jl
```
This generates the file `output/directionality_stats.csv`.

In order to make our algorithms more efficient, we employ an algorithm for
detecting the more efficient direction given a graph.
These algorithms can be found in
`QuantumPathfinding/src/directionality_algorithms.jl`.
To evaluate these algorithms, use the following script:
```bash
./benchmark/evaluate_directionality_algorithms.jl
```
This prints 4 metrics:
- algorithm complexity: The average number of function calls when using the
  specified algorithm.
- race complexity: The average number of function calls when using a racing algorithm
  (i.e. multithreading and racing)
- unweighted accuracy: The absolute accuracy of the algorithm.
- weighted accuracy: The accuracy of the algorithm weighted by the diference in
  complexity between forward and backward runs.