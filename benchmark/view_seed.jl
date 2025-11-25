#!/usr/bin/env -S julia --color=yes --startup-file=no
using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

include("graph_utils.jl")
using .GraphUtils
using RepeaterPlacement
using Graphs
using Random
using Plots
using StableRNGs
using QuantumPathfinding

using ArgParse

s = ArgParseSettings(description =
"Generates a plot of a repeater graph based on a seed and number of repeaters.")

@add_arg_table s begin
    "--seed", "-s"
        help = "a 64-bit integer seeding the graph."
        arg_type = UInt64
        required = true
    "--num-repeaters", "-n"
        help = "a non-negative integer counting the repeaters (not including " *
        "end nodes) in the graph."
        arg_type = Int
        required = true
    "--alpha", "-a"
        help = "Waxman alpha parameter"
        arg_type = Float64
        default = 0.5
    "--beta", "-b"
        help = "Waxman beta parameter"
        arg_type = Float64
        default = 0.9
    "--scale"
        help = "scale parameter"
        arg_type = Float64
        default = 300
    "--output", "-o"
        help = "a path to the file where the resulting plot will be saved."
end
parsed_args = parse_args(ARGS, s)

if isnothing(parsed_args["output"])
    parsed_args["output"] = "output/" * string(parsed_args["seed"]) * "_" *
                            string(parsed_args["num-repeaters"]) * ".pdf"
    mkpath(dirname(parsed_args["output"]))
end

graph, coordinates = generate_random_graph(parsed_args["num-repeaters"], parsed_args["scale"];
                                           alpha=parsed_args["alpha"], beta=parsed_args["beta"],
                                           rng=StableRNG(parsed_args["seed"]))
remove_unusable_edges!(graph, 1, 2)
plot_node_locations(coordinates, [graph]; annotation_offset = 1, annotation_fontsize = 4,
                    markersize = 2)
savefig(parsed_args["output"])
println(parsed_args["output"])

# 7380715362600041643
