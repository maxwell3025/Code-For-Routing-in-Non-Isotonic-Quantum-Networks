#!/usr/bin/env -S julia --color=yes --startup-file=no
using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

using CSV
using DataFrames
using Plots
using Tar
using JSON
using ArgParse
using Measures
using Statistics

s = ArgParseSettings(description = "TODO")

@add_arg_table s begin
    "--input", "-i"
        help = "a path to a tar file used to generate the plot"
        required=true
    "--output", "-o"
        help = "a path to the file where the plot fill be saved"
    "--exclude", "-e"
        help = "A list of algorithms to exclude"
        action = :store_arg
        nargs = '+'
        arg_type = String
        default = []
    "--series", "-s"
        help = "a list of series"
        action = :store_arg
        nargs = '+'
        arg_type = String
        default = []
end
parsed_args = parse_args(ARGS, s)

if !isempty(parsed_args["exclude"])
    n_exclusions = length(parsed_args["exclude"])
    println("Excluding $n_exclusions group$(n_exclusions==1 ? "" : "s"):")
    for group_name in parsed_args["exclude"]
        println(" - $group_name")
    end
end

if isnothing(parsed_args["output"])
    parsed_args["output"] = "output/tradeoff_plot.png"
    mkpath(dirname(parsed_args["output"]))
end

print(join([
    "Generating charts based on ",
    parsed_args["input"],
    "\n"
]))

println(parsed_args["series"])

output_folder = joinpath(@__DIR__, "../output")
rm(joinpath(output_folder, "temp"), force=true, recursive=true)
mkpath(joinpath(output_folder, "temp"))
Tar.extract(parsed_args["input"], joinpath(output_folder, "temp"))

results = DataFrame(CSV.File(joinpath(output_folder, "temp/results.csv")))

results = filter(row -> !(row["algorithm"] in parsed_args["exclude"]), results)

results = filter(row -> (row["num_repeaters"] == 50), results)

readable_names = Dict(
    "naive_dijkstra"=>"Extended Dijkstra",
    "dijkstra"=>"BeFS with Utility",
    "fake_enumeration"=>"Enumeration",
    "a_star_with_perfect_coherence"=>"BeFS-EXACT",
    "a_star"=>"BeFS-HEURISTIC without Prefix Bounding",
    "prefix_bounding"=>"BeFS-HEURISTIC",
    "simulated_annealing_1"=>"Simulated Annealing (1 Steps)",
    "simulated_annealing_2"=>"Simulated Annealing (2 Steps)",
    "simulated_annealing_5"=>"Simulated Annealing (5 Steps)",
    "simulated_annealing_10"=>"Simulated Annealing (10 Steps)",
    "simulated_annealing_20"=>"Simulated Annealing (20 Steps)",
    "simulated_annealing_50"=>"Simulated Annealing (50 Steps)",
    "simulated_annealing_100"=>"Simulated Annealing (100 Steps)",
    "simulated_annealing_200"=>"Simulated Annealing (200 Steps)",
    "simulated_annealing_500"=>"Simulated Annealing (500 Steps)",
    "genetic_algorithms_1"=>"Genetic Algorithm (1 Steps)",
    "genetic_algorithms_2"=>"Genetic Algorithm (2 Steps)",
    "genetic_algorithms_5"=>"Genetic Algorithm (5 Steps)",
    "genetic_algorithms_10"=>"Genetic Algorithm (10 Steps)",
    "genetic_algorithms_20"=>"Genetic Algorithm (20 Steps)",
    "genetic_algorithms_50"=>"Genetic Algorithm (50 Steps)",
)

transform!(results, "algorithm" => ByRow(alg -> readable_names[alg]) => "algorithm")

transform!(results, :cost =>
                    (cost -> min.(cost, 0)) =>
                    :cost)

costs = combine(groupby(results, :seed), :cost => minimum => :min_cost, renamecols=false)
leftjoin!(results, costs, on=:seed)

function get_inefficiency(cost, min_cost)
    if min_cost == 0
        return 0
    else
        return 1 - (cost / min_cost)
    end
end

transform!(results, [:cost, :min_cost] =>
                    ((cost, min_cost) -> get_inefficiency.(cost, min_cost)) =>
                    :relative_deficit)

results = results[:, [:time, :cost, :algorithm, :function_calls, :relative_deficit]]

deviations = combine(groupby(results, :algorithm),
                     :time => std,
                     :relative_deficit => std,
                     :cost => std,
                     :function_calls => std,
                     nrow => :count,
                     renamecols=false)
means =      combine(groupby(results, :algorithm),
                     :time => mean,
                     :relative_deficit => mean,
                     :cost => mean,
                     :function_calls => mean,
                     renamecols=false)

x_column = :function_calls

function extract_series(means, deviations)
    series_data = Dict()
    for series_prefix in parsed_args["series"]
        println(series_prefix)

        series_means = filter(row -> startswith(row.algorithm, series_prefix), means)
        series_deviations = filter(row -> startswith(row.algorithm, series_prefix), deviations)

        permutation = sortperm(series_means, x_column)
        series_means = series_means[permutation, :]
        series_deviations = series_deviations[permutation, :]

        println(series_means)
        println(series_deviations)

        means = filter(row -> !startswith(row.algorithm, series_prefix), means)
        deviations = filter(row -> !startswith(row.algorithm, series_prefix), deviations)

        series_data[series_prefix] = (series_means, series_deviations)
    end
    return series_data, means, deviations
end

(series_data, means, deviations) = extract_series(means, deviations)

println(means)

MARKER_OPTIONS = [
    :circle,
    # :rect,
    :diamond,
    # :hexagon,
    # :cross,
    # :xcross,
    :utriangle,
    :dtriangle,
    # :rtriangle,
    # :ltriangle,
    # :pentagon,
    # :heptagon,
    # :octagon,
    # :star4,
    :star5,
    :star6,
    :star7,
    :star8,
    # :vline,
    # :hline,
    :+,
    :x,
    :uparrow,
    :downarrow
]

LINESTYLE_OPTIONS = [
    :solid,
    :dash,
    :dot,
    :dashdot,
    :dashdotdot
]

function rescale_func(x)
    println(x)
    if x > 10000.0
        return x / 1e9
    end
    return x
end

if !isempty(means)
    scatter!(rescale_func.(means[!, x_column]),
             means.relative_deficit,
             group = means.algorithm,
             marker = MARKER_OPTIONS[1:nrow(means)],
             markersize = 10,
             xerr = deviations[!, x_column] ./ sqrt.(deviations.count) .* rescale_func.(means[!, x_column]) ./ means[!, x_column],
             yerr = deviations.relative_deficit ./ sqrt.(deviations.count))
end

for (series_name, (means, deviations)) in pairs(series_data)
    plot!(means[!, x_column],
          means.relative_deficit,
          ribbon = deviations.relative_deficit ./ sqrt.(deviations.count),
          fillalpha = 0.35,
          label = series_name)
end

plot!(xlabel="Query Count",
      ylabel="Relative SKR Inefficiency",
      title="Relative SKR Inefficiency vs. Query Count",
      xscale=:log10,
      leg=:topright,
      legendfontsize=8,
      foreground_color_legend = nothing,
      background_color=:transparent,
      xlims=[1,1e6],
      xticks=([1e0,        1e1,        1e2,        1e3,        1e4,        1e5,         1e6],
              ["10⁰",
               "10¹",
               "10²",
               "10³",
               "10⁴",
               "10¹⁴",
               "10¹⁵"]),
      ylims=[0,1],
      dpi=500,
      ms=5)

savefig(parsed_args["output"])
