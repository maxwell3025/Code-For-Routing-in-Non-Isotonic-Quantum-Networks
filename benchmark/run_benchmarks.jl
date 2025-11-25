#!/usr/bin/env -S julia --color=yes --startup-file=no
using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

include("./graph_utils.jl")
include("./benchmarks.jl")

using .GraphUtils
using .BenchmarkSuite
using ArgParse
using Dates
using JSON
using Tar
using Logging
using LoggingExtras

using QuantumPathfinding

## 

logger_sink = FormatLogger() do io, args
    println(io, "[", args.level, " ", now(), "] ", args.message)
    flush(io)
end;

global_logger(logger_sink)

##

@info "Parsing Args"

s = ArgParseSettings(description =
"Benchmarks a set of algorithms on randomly generated graphs.")

@add_arg_table s begin
    "--alpha", "-a"
        help = "Waxman alpha parameter"
        arg_type = Float64
        default = 0.5
    "--beta", "-b"
        help = "Waxman beta parameter"
        arg_type = Float64
        default = 0.9
end
parsed_args = parse_args(ARGS, s)

##

@info "Generating Algorithm List"

# algorithms
dijkstra = make_a_star_algorithm(Topological(), UtilityMeritFunction(), false, true)
a_star_with_perfect_coherence = make_a_star_algorithm(Topological(), CoherentMeritFunction(), false, true)
a_star = make_a_star_algorithm(Topological(), HeuristicMeritFunction(), false, true)
prefix_bounding = make_a_star_algorithm(Topological(), HeuristicMeritFunction(), true, true)

# config
algorithms = Any[
    (enumeration,                               "enumeration",                               "Enumeration",                                ),
    # (fake_enumeration,                          "fake_enumeration",                          "Fake Enumeration",                           ),
    # (dfs,                                       "dfs",                                       "Depth-First Search",                         ),
    # (bfs,                                       "bfs",                                       "Breadth-First Search",                       ),
    (naive_bfs,                                 "naive_bfs",                                 "Naive BFS"                                   ),
    # (naive_kruskal,                             "naive_kruskal",                             "Naive Kruskal"                               ),
    (dijkstra,                                  "dijkstra",                                  "BeFS with Utility",                          ),
    (naive_dijkstra,                            "naive_dijkstra",                            "Extended Dijkstra",                          ),
    (a_star_with_perfect_coherence,             "a_star_with_perfect_coherence",             "BeFS-EXACT",                                 ),
    # (a_star,                                    "a_star",                                    "A*",                                         ),
    # (a_star_inconsistent,                       "a_star_inconsistent",                       "A* With Inconsistent Metric",                ),
    (prefix_bounding,                           "prefix_bounding",                           "BeFS-HEURISTIC",                             ),
]

function add_algorithms!(algorithms)
    for i in [100, 200, 500]
        push!(algorithms, (function(args...; kwargs...)
                            simulated_annealing(args...; kwargs..., num_iterations = i)
                        end, "simulated_annealing_$i", "Simulated Annealing"))
    end

    for i in [10, 20, 50]
        push!(algorithms, (function(args...; kwargs...)
                            genetic_algorithm(args...; kwargs..., num_generations = i)
                        end, "genetic_algorithms_$i", "Genetic Algorithms"))
    end
end

add_algorithms!(algorithms)

##

@info "Generating Graphs"

repeater_counts = 1
scales = [300]
alphas = [parsed_args["alpha"]]
betas = [parsed_args["beta"]]
num_trials = 100

graphs = GraphUtils.generate_random_graphs(
    repeater_counts, scales, alphas, betas, num_trials
)

##

@info "Creating Cost Functions"

link_fidelities = [0.96]
coherence_times = [10.0]

cost_fcts = []
for link_fidelity in link_fidelities
    for coherence_time in coherence_times
        cost_fct = create_depolarizing_swapasap_cost_function(
            link_fidelity=link_fidelity,
            coherence_time=coherence_time,
            positive_skr_only=false,
        )
        push!(cost_fcts, (link_fidelity, coherence_time, cost_fct))
    end
end

##

@info "Writing Metadata"

output_folder = joinpath(@__DIR__, "../output")
temp_folder = joinpath(output_folder, "temp")

rm(temp_folder, force=true, recursive=true)
mkpath(temp_folder)

"Return the shortened hash of the latest Git commit."
function latest_git_commit_hash()
    old_path = pwd()
    cd(@__DIR__)
    output = readchomp(`git rev-parse --short HEAD`)
    cd(old_path)
    return output
end

timestamp_string = Dates.format(Dates.now(), "yyyy-mm-dd-HH-MM-SS")
metadata = Dict(
    "hash" => latest_git_commit_hash(),
    "timestamp" => timestamp_string,
    "repeater_counts" => repeater_counts,
    "scales" => scales,
    "alphas" => alphas,
    "betas" => betas,
    "num_trials" => num_trials,
    "link_fidelities" => link_fidelities,
    "coherence_times" => coherence_times,
)
open(joinpath(temp_folder, "metadata.json"), "w") do file
    JSON.print(file, metadata)
end

##

@info "Running Benchmarks"

BenchmarkSuite.run_benchmarks(algorithms, graphs, cost_fcts, joinpath(temp_folder, "results.csv"))

##

@info "Saving Results"

archive_name = join([timestamp_string, ".tar"])
Tar.create(temp_folder, joinpath(output_folder, archive_name))

@info "Complete"
