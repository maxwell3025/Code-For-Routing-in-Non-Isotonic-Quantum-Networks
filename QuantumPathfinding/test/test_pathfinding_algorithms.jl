using Test
using QuantumNetworkRecipes
using RepeaterPlacement
using QuantumPathfinding
using Graphs: all_simple_paths, SimpleGraph, edges, Edge, src, dst, add_edge!
using SimpleWeightedGraphs
using StableRNGs
using LinearAlgebra: norm

function test_remove_unusable_edges(graph, source, destination)
    graph = deepcopy(graph)

    expected_edges = []
    for path in all_simple_paths(graph, 1, 2)
        for i in 1:(length(path) - 1)
            push!(expected_edges, Edge(path[i], path[i + 1]))
        end
    end

    remove_unusable_edges!(graph, source, destination)
    actual_edges = collect(edges(graph))

    actual_edges = [Set([src(x), dst(x)]) for x in actual_edges]
    expected_edges = [Set([src(x), dst(x)]) for x in expected_edges]
    @test Set(actual_edges) == Set(expected_edges)
end

@testset "remove_unusable_edges" begin
    rng = StableRNG(2)
    g = SimpleGraph(10, 15; rng)
    @testset "Random graph" test_remove_unusable_edges(g, 1, 2)
    @testset "Random graph with source and destination swapped" test_remove_unusable_edges(g, 2, 1)
end

"""
    cost_max_plus_len(path; kwargs...)

A cost function where the cost of a path is the maximum of its edge weights plus its number of
edges.

This cost function is non-isotonic, weakly ordered under dominance relations, and is minimized
by some equidistant linear path (see below for definitions).

# Arguments
- `path::Path`: the path which we are finding the cost for.

# Definitions
- Non-isotonic: A cost function is non-isotonic if there exists some pair of paths (p, q) where the
    last node of p and the last node of q are the same, and extending p and q with the same edge
    changes their relative ordering with respect to the cost function.
    For instance, p might have a cost of 3, and q might have a cost of 4. If we can add an edge to
    the end of p and to the end of q, and p now has a cost of 6 and q has a cost of 5, then our
    cost function is non-isotonic.
- Dominance: A path p is said to dominate q if the edges in p map to some ordered subset of q where
    each edge in p maps to an edge in q that is the same length or longer.
    In other words, p dominates q if we can construct q from p by adding edges and increasing
    lengths.
    We say that a cost function is weakly ordered under dominance relations if "p dominates q"
    implies that the cost of p is at most the cost of q.
- Equidistant linear path: This definition only applies to Euclidean graphs. An equidistant linear
    path is a path whose nodes lie on a straight line from the start node to the end node and where
    each edge displacement is equal.
    A cost function is minimized by an equidistant linear path if, for any arbitrary pair of points,
    the minimum cost can be achieved by constructing an equidistant linear path.
"""
cost_max_plus_len(path; kwargs...) = begin
    cost = maximum(path.lengths) + length(path)
    return cost, Dict{Symbol, Any}(kwargs...)
end

coherence_time=10.
link_fidelity=.99
skr_cost_fn = create_depolarizing_swapasap_cost_function(coherence_time=coherence_time,
                                                         link_fidelity=link_fidelity)

# make a test graph that looks like a triangle:
#  1_
#  | \_ 5
# 3|   \_
#  |     \_
#  3-------2
#      4
triangle_coords = Coordinates([3 0;
                               0 4],
                              [0;
                               0])
triangle_graph = build_graph(triangle_coords)

# prefix bounding used to return the direct path [1, 2] even though [1, 3, 4, 2] is better
trapezoid_coords = Coordinates([0 50;
                                0 0],
                               [0  25;
                                10 10])
trapezoid_graph = SimpleWeightedGraph(RepeaterPlacement.num_nodes(trapezoid_coords))
for (i, j) in [(1, 2), (1, 3), (3, 2), (3, 4), (4, 2)]
    d = norm(node(trapezoid_coords, i) - node(trapezoid_coords, j))
    add_edge!(trapezoid_graph, i, j, d)
end

# graph with two end nodes, one repeater, and no edges
empty_coords = Coordinates([0 10;
                            0 0],
                           [0;
                            10])
empty_graph = SimpleWeightedGraph(RepeaterPlacement.num_nodes(empty_coords))

function test_algorithm(algorithm, cost_fn, graph, coords)
    path, cost = algorithm(cost_fn, graph, 1, 2; coordinates=coords, coherence_time=coherence_time, link_fidelity=link_fidelity)
    best_path, best_cost = enumeration(cost_fn, graph, 1, 2)
    @test path == best_path
    @test typeof(cost) == typeof(best_cost)
end

"Test that `algorithm` returns the same result as `enumeration` on every test case."
function test_algorithm_all_cases(algorithm)
    @testset "Triangle graph with cost_max_plus_len" test_algorithm(algorithm, cost_max_plus_len, triangle_graph, triangle_coords)
    @testset "Triangle graph with SKR cost function" test_algorithm(algorithm, skr_cost_fn, triangle_graph, triangle_coords)
    @testset "Trapezoid graph with SKR cost function" test_algorithm(algorithm, skr_cost_fn, trapezoid_graph, trapezoid_coords)
    @testset "Empty graph" test_algorithm(algorithm, skr_cost_fn, empty_graph, empty_coords)
end

a_star = make_a_star_algorithm(Topological(), HeuristicMeritFunction(), false, false)
prefix_bounding = make_a_star_algorithm(Topological(), HeuristicMeritFunction(), true, false)
a_star_with_perfect_coherence = make_a_star_algorithm(Topological(), CoherentMeritFunction(), false, false)

@testset "a_star" test_algorithm_all_cases(a_star)
@testset "a_star_inconsistent" test_algorithm_all_cases(a_star_inconsistent)
@testset "prefix_bounding" test_algorithm_all_cases(prefix_bounding)
@testset "prefix_bounding_precalculations" test_algorithm_all_cases(prefix_bounding_precalculations)
@testset "a_star_with_perfect_coherence" test_algorithm_all_cases(a_star_with_perfect_coherence)
