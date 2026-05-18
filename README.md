# quantum_pathfinding

In this project, we develop pathfinding algorithms that are suited for quantum-repeater networks.
For such networks, the cost assicated with a path may not behave isotonically.
As a consequence, traditional pathfinding methods such as Dijkstra's algorithm are not guaranteed to converge to the best path.

We are planning to work on (at least) the following two pathfinding algorithms:
- one based on simulated annealing;
- one based on genetic algorithms.

Below, under the Context header, you can find a (slightly modified) version of the initial email sent to the members of this team, giving some more background information.


# Installation

This repository includes Manifest.toml files to minimize dependency issues and inconsistencies between different installations.
It is also great to maximize reproducibility of all results that we generate, which is important when writing a paper.
To install your local installation, just activate the project (go to the top folder of this repository, enter Julia, enter Pkg mode using `]` and do `activate .`) and then run `Pkg.instantiate()` (you can just type `instantiate` when in Pkg mode and hit enter).


# Structure

All functions and structures that we actually want to reuse are contained in the `QuantumPathFinding` package, which is contained by this folder.
Please add new functionality also to this package.
It makes the workflow in terms of import statements etc a bit easier, and allows us for better testing of the core code.
Whenever new code is added to the package, make sure to add corresponding tests.
To test the package, activate it (use `]` to go to Pkg mode and enter `activate QuantumPathfinding`, assuming you are in the root folder).
Then, while in Pkg mode, simply enter `test`.
All tests need to succeed before code can ever be merged to main, be sure to check this!


# Running

This code has been tested with the following Julia version(s):
- 1.12.1

To verify that your Julia version, run the following command:
```bash
julia --version
```

To install all dependencies, run the following command:
```bash
julia --project=. --eval="using Pkg; Pkg.instantiate()"
```

To run the benchmarking code, run the following command:
```bash
julia --project=. benchmark/run_benchmarks.jl
```
This will generate a [.tar file](https://www.gnu.org/software/tar/manual/html_node/Standard.html) formatted as follows:
```
20XX-XX-XX.tar
+-results.csv
+-metadata.json
```

To run the plot generation code, run the following command:
```bash
./benchmark/generate_plots.jl --input path/to/my/data.tar
```

To run the scatterplot generation code, run the following command:
```bash
./benchmark/generate_tradeoff_scatter.jl --input path/to/my/data.tar --series "Simulated Annealing" "Genetic Algorithm"
```

For the non-isotonicity heatmaps, there is a Julia notebook at `benchmark/plot_heatmap.jl` for generating those figures.

# Testing

To run tests on `QuantumPathfinding`, run the following command
```bash
julia --project=QuantumPathfinding --eval="using Pkg; Pkg.test()"
```

Note that this currently just states how many lines are covered without actually indicating which lines those are.

To look at a given seed/num repeater combination, use `benchmark/view_seed.jl`.
```bash
./benchmark/view_seed.jl -s 123456789 -n 10
```

# Directionality
See `directionality/README.md` for more info.
