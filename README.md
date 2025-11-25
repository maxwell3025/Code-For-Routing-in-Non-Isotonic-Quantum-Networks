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


# Context

A quantum network provides entanglement as a service to its end nodes, but actually realizing such a network is in fact quite difficult; the current state of the art is a network with three nodes in a lab environment (https://arxiv.org/abs/2102.04471), or a connection with two nodes over tens of kilometers outside of the lab (one of these recent experiments was done in Boston http://arxiv.org/abs/2310.01316).

A particular outstanding challenge that requires combining the best of the above two experiments, is to make entanglement over long distances.
Because photon loss in fiber scales exponentially with its length, direct entanglement generation between two nodes will be almost impossible when distances exceed ~100 km, even if we become really good at manipulating quantum systems.
Scaling to larger distances will require the construction of so-called quantum repeaters, which can act as intermediate nodes to split the total distance into smaller, more manegable segments.
The no-cloning theorem however means that these repeaters cannot simply "amplify" a signal as one would do in classical networks, and some clever tricks are required.
Most commonly, people investigate schemes based on "entanglement swapping", where a repeater makes entanglement with both its neighbors and then performs a measurement on its qubits in the Bell basis, thereby transforming the four-qubit state into a two-qubit entangled state shared by both neighbors.
Other types of quantum repeaters also exist; if you are interested, you could check out these reviews: https://ieeexplore.ieee.org/document/7010905 (a bit older but I think it's good), https://arxiv.org/abs/2212.10820 (newer but I don't know it was well, at least this one is freely accessible though).

If you need to bridge a really long distance, you can put many quantum repeaters in between the end nodes, making what is known as a repeater chain.
Even when limiting just to the swapping-based repeaters, there are still many interesting questions that need to be addressed about such chains.
An example of this is what protocols to execute; this question is especially important as repeaters will not be perfect quantum devices.
Rather, they will have noisy quantum gates and noisy quantum memory, which means that the "fidelity" of quantum states will degrade as time passes and more operations are performed on them (this can be expressed using a density matrix: we start with a pure Bell state, and then the density matrix becomes more and more mixed, meaning that we are increasingly less certain that we actually have the state that we want to make).

Currently I am interested in taking a step further and going beyond chains to more general quantum networks.
Such a network consists of a number of end nodes that want (pairwise) entanglement and repeaters that can help make entanglement.
A very interesting question in such networks is routing.
In its simplest form, this question is the following: if two specific end nodes want to share entanglement, which repeater path through the network should they be using to realize that? Routing can be phrased in many different ways though (e.g., we can ask for entangled states shared by multiple pairs of end nodes at the same time, or we may need the routes to be robust against network failure) and a whole bunch of different people have investigated that already (see this recent review if you're interested: https://arxiv.org/abs/2408.01234).
However, I think many of them are making very specific or very simplifying assumptions, basically pretending a bit too much that this is a classical routing problem.
As a result, I think there still does not exist a good solution even to the simple version of routing where we just want to select the single best path through a network between a pair of end nodes.
This is where our project comes in!


# Project

Something that most routing papers fail to address, is the fact that the "quality" of a repeater path is not typically "isotonic".
What does this mean? Imagine that we have two paths from node A to B, denoted path p1 and p2.
Let the quality of the first path be better than the quality of the second path, Q(p1) > Q(p2).
Then, if we have an edge e between node B and C, we can make two paths between nodes A and C by simply adding edge e to the end of the paths to B.
Let me denote those new paths p1 + e and p2 + e.
Then, the quality function Q is isotonic if Q(p1) > Q(p2) implies Q(p1 + e) > Q(p2 + e).
That is, the ordering between paths cannot be changed by adding something to the end of the paths.
Isotonicity is a basic assumption in most existing path finding algorithms (such as Dijkstra's algorithm and extensions of it, or Yen's algortihm).
The fact that it may not be obeyed in the quantum case is therefore a big problem if you want to do routing in quantum networks! While first noticed in https://ieeexplore.ieee.org/abstract/document/8068178 already in 2017, I think most people working in routing are just completely ignoring that fact (even the routing review I shared with you above doesn't even mention the word "isotonic").

The 2017 paper has the following solution around isotonicity: just enumerate all possible paths, calculate the quality of each of them, and then pick the best! However, the number of paths in a network scales superexponentially with the number of nodes in a network, and therefore this method works extremely bad for large networks.
Recently this became a very tangible problem for me.
In a project that I'm currently concluding, I'm trying to optimize the design of a quantum network by choosing where best to place quantum repeaters in two dimensions.
Assessing how good a certain choice of placement is required finding best paths and assessing their quality, and this quickly becomes by far the most time-consuming part of the optimization, making optimization on large networks almost impossible.
The optimization was done using techniques from simulated annealing - for a fun example of what such an optimization looks like, see the gif attached to this email.

This leads us to an important open question: can we do better than just enumerating all paths? I think we can! So far I have come up with a technique based on path pruning that performs a little better and should converge to the optimum, but it is still really slow for bigger networks.
However, when doing routing, you don't necessarily need to always find the provably best path; just finding a very good path is already fantastic! In order to find such paths, I think we can use optimization metaheuristics in a straightforward manner.
In particular, I think we should be able to use simulated annealing and genetic algorithms.
These, and perhaps other techniques, may help us find good paths quickly.
Being able to do that would be very valuable, not only to better optimize the placement of quantum repeaters, but also to do real-time routing in future large-scale quantum networks.


# Goal

In this project, I would like to challenge you to come up with a path finding algorithm that provides a good tradeoff between finding a good path and having a short runtime.
As mentioned above, obvious candidates would be simulated annealing and genetic algorihtms, but if you have any other ideas I am very interested.

As a final result of this project, I'm hoping to write a paper with everybody who made a significant contribution where we introduce a number of different path-finding algorithms that work for non-isotonic cost functions.
Then, we benchmark each of these algorithms for cost functions that are based on quantum repeaters on random networks of varying size, to map the tradeoff between quality and runtime that each algorithm provides.
This can then help other people decide which of the algorithms would be most suited to their use case.
Of course, it will be particularly cool if we can present an algorithm that almost always converges to the optimum with only very little runtime.
An important part of the final deliverable will be publishing efficient implementations of the algorithms in an open-source repository along with the paper.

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
