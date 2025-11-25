module BenchmarkSuite

include("./graph_utils.jl")

using .GraphUtils
using CSV
using DataFrames
using Profile
using StableRNGs

export run_benchmarks

"A wrapper around a function to track how many times it's called."
mutable struct CountedFunction{T}
    const f::T
    counter::Int
end

function (cf::CountedFunction)(args...; kwargs...)
    cf.counter += 1
    cf.f(args...; kwargs...)
end

"""
Benchmark a single algorithm with a cost function and graph.

Arguments:
- `algorithm`: Function implementing the algorithm to benchmark.
- `cost_fct`: Cost function for path evaluation.
- `graph`: Graph object representing the quantum network.
- `coords`: List of coordinates for the nodes.
- `start_node`: Start node index.
- `end_node`: End node index.

Returns: Tuple `(path_hash, time, memory, function_calls, cost)`
"""
function benchmark_algorithm(algorithm, cost_fct, graph, coords, start_node, end_node; kwargs...)
    counted_cost_fct = CountedFunction(cost_fct, 0)
    memory = @allocated begin
        time = @elapsed begin
            # don't return cost?
            path, reported_cost = algorithm(counted_cost_fct, graph, start_node, end_node;
                                   coordinates=coords, kwargs...)
        end
    end
    cost, _ = cost_fct(path)
    hash(path), time, memory, counted_cost_fct.counter, cost, reported_cost
end

"""
Benchmark a set of algorithms over multiple configurations and save results in a CSV file.

Arguments:
- `algorithms`: Vector of tuples `(algorithm, algorithm_id, algorithm_name)`.
- `graphs`: Vector of named tuples `(num_repeaters, scale, alpha, beta, seed, graph, coords,
            start_node, end_node)`.
- `cost_fcts`: Vector of tuples `(link_fidelity, coherence_time, cost_fct)`.
- `output_path`: Path of the file where the results will be logged.
"""
function run_benchmarks(algorithms, graphs, cost_fcts, output_path)
    csv_lock = ReentrantLock()
    data_template = DataFrame((
        # Algorithm
        algorithm = String[],
        name = String[],
        # Graph
        num_repeaters = Int64[],
        scale = Float64[],
        alpha = Float64[],
        beta = Float64[],
        seed = UInt64[],
        # Cost function
        link_fidelity = Float64[],
        coherence_time = Float64[],
        # Benchmark results
        path_hash = UInt64[],
        time = Float64[],
        memory = Int64[],
        function_calls = Int64[],
        cost = Float64[],
        reported_cost = Float64[],
    ))
    CSV.write(output_path, data_template)

    Threads.@threads :greedy for g in graphs
        Threads.@threads :greedy for (link_fidelity, coherence_time, cost_fct) in cost_fcts
            Threads.@threads :greedy for (algorithm, algorithm_id, algorithm_name) in algorithms
                rng = StableRNG(g.seed)
                graph, coords = generate_random_graph(
                                    g.num_repeaters, g.scale; alpha=g.alpha, beta=g.beta, L=g.scale, rng=rng
                                )
                path_hash, time, memory, func_calls, cost, reported_cost = benchmark_algorithm(
                    algorithm, cost_fct, graph, coords, g.start_node, g.end_node;
                    link_fidelity=link_fidelity,
                    coherence_time=coherence_time
                )
                result = copy(data_template)
                push!(result, (
                    algorithm_id, algorithm_name,
                    g.num_repeaters, g.scale, g.alpha, g.beta, g.seed,
                    link_fidelity, coherence_time,
                    path_hash, time, memory, func_calls, cost, reported_cost
                ))
                @lock csv_lock CSV.write(output_path, result, append=true)
            end
        end
    end
end

end
