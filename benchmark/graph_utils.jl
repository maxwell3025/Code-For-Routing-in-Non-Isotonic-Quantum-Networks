module GraphUtils

using Graphs
using Random
using StableRNGs
using Logging

using RepeaterPlacement

export generate_random_graph, generate_random_graphs

"""
Generate a random graph for benchmarking.

Repeaters are randomly distributed in an axis-aligned square that is `scale`-kilometers by
`scale`-kilometers, and the end nodes are placed on the diagonal at equal distances from the center.

Arguments:
- `N`: The number of repeaters.
- `scale`: The side length of the square in kilometers.
- `distance`: The distance between the end nodes in kilometers. By default, this is set as
              `scale / sqrt(2)`, which places the end nodes at `(scale/4, scale/4)` and
              `(scale*3/4, scale*3/4)`.
- `alpha`: The soft distance limit on connections, a positive real number.
- `beta`: The baseline edge probability between 0 and 1.
- `L`: The scale for the Waxman graph generation.
- `rng`: A pseudorandom number generator used to determine repeater positions and connections.

Returns: Graph object and Coordinates object.
Within the graph, the first 2 nodes are the start and end nodes.
"""
function generate_random_graph(N, scale; distance = scale / sqrt(2), alpha = 0.1, beta = 0.4,
                               L = nothing, rng = Random.default_rng())
    if isnothing(L)
        L = scale
    end
    offset = distance / (2 * sqrt(2))
    random_coordinates = initialize_random(0, N, scale, rng)
    random_coordinates = add_end_node(random_coordinates, [scale * 0.5 - offset, scale * 0.5 - offset])
    random_coordinates = add_end_node(random_coordinates, [scale * 0.5 + offset, scale * 0.5 + offset])
    return build_waxman_graph(random_coordinates, beta, alpha, L, rng), random_coordinates
end

"""
Generate a set of random graphs for benchmarking.

This calls `generate_random_graph` and ensures the graphs have a path from the start to the end.

Returns: A vector of named tuples `(num_repeaters, scale, alpha, beta, seed, graph, coords,
start_node, end_node)`.
"""
function generate_random_graphs(repeater_counts, scales, alphas, betas, num_trials)
    graphs = []
    graphs_lock = ReentrantLock()
    Threads.@threads :greedy for num_repeaters in repeater_counts
        Threads.@threads :greedy for scale in scales
            Threads.@threads :greedy for alpha in alphas
                Threads.@threads :greedy for beta in betas
                    Threads.@threads :greedy for _ in 1:num_trials
                        seed = rand(UInt64)
                        rng = StableRNG(seed)
                        graph, coords = generate_random_graph(
                                            num_repeaters, scale; alpha=alpha, beta=beta, L=scale, rng=rng
                                        )
                        while !has_path(graph, 1, 2)
                            seed = rand(UInt64)
                            rng = StableRNG(seed)
                            graph, coords = generate_random_graph(
                                                num_repeaters, scale; alpha=alpha, beta=beta, L=scale, rng=rng
                                            )
                        end
                        @lock graphs_lock push!(graphs, (num_repeaters=num_repeaters,
                                                         scale=scale,
                                                         alpha=alpha,
                                                         beta=beta,
                                                         seed=seed,
                                                         start_node=1,
                                                         end_node=2))
                    end
                end
            end
        end
    end
    graphs
end

end
