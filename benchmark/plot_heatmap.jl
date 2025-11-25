using CSV
using DataFrames
using Plots
using Revise
using Statistics
using Tar

##

function read_results(file)
    temp_folder = joinpath(@__DIR__, "../output/temp")
    rm(temp_folder, force=true, recursive=true)
    Tar.extract(file, temp_folder)
    DataFrame(CSV.File(joinpath(temp_folder, "results.csv")))
end

function has_matching_paths(row1, row2)
    row1.path_hash == row2.path_hash ? 1 : 0
end

function has_differing_paths(row1, row2)
    row1.path_hash != row2.path_hash ? 1 : 0
end

function skr_is_zero(row1, row2)
    best_skr = max(0, -row1.cost)
    best_skr == 0 ? 1 : 0
end

# function skr_diff(row1, row2)
#     (-row1.cost) - (-row2.cost)
# end

# function relative_skr_diff(row1, row2)
#     skr_diff(row1, row2) / (-row1.cost)
# end

function relative_skr_diff_positive(row1, row2)
    best_skr = max(0, -row1.cost)
    actual_skr = max(0, -row2.cost)
    diff = best_skr - actual_skr
    best_skr == 0 ? 0 : diff / best_skr
end

function relative_skr_diff_positive_exclude_zero(row1, row2)
    best_skr = max(0, -row1.cost)
    actual_skr = max(0, -row2.cost)
    diff = best_skr - actual_skr
    best_skr == 0 ? nothing : diff / best_skr
end

function seed_metric(group, metric_fn, alg1, alg2)
    row1 = first(filter(row -> row.algorithm == alg1, group))
    row2 = first(filter(row -> row.algorithm == alg2, group))
    metric_fn(row1, row2)
end

function average(df, metric_fn, alg1, alg2)
    grouped_df = groupby(df, :seed)
    vals = [seed_metric(group, metric_fn, alg1, alg2) for group in grouped_df]
    filter!(x -> !isnothing(x), vals)
    mean(vals)
end

function parameter_data(results, metric_fn, alg1, alg2)
    grouped_results = groupby(results, [:link_fidelity, :coherence_time])
    [(key.link_fidelity, key.coherence_time, average(group, metric_fn, alg1, alg2))
     for (key, group) in pairs(grouped_results)]
end

function plot_heatmap(data, title, clims)
    link_fidelities = [x[1] for x in data]
    sort!(link_fidelities)
    unique!(link_fidelities)

    coherence_times = [x[2] for x in data]
    sort!(coherence_times)
    unique!(coherence_times)

    matrix = Matrix{Float64}(undef, length(coherence_times), length(link_fidelities))
    for (link_fidelity, coherence_time, value) in data
        i = searchsortedfirst(link_fidelities, link_fidelity)
        j = searchsortedfirst(coherence_times, coherence_time)
        matrix[j, i] = value
    end

    plot(
        string.(round.(link_fidelities, digits=4)), string.(round.(coherence_times, digits=2)), matrix,
        seriestype=:heatmap,
        xlabel="Link Fidelity", ylabel="Coherence Time (s)",
        title=title,
        clims=clims,
        # aspect_ratio=1,
    )
end

##

# file = "output/parameter-test/data9.tar"
file = "output/parameter-test.tar"
raw_results = read_results(file)

##

alpha = 0.5
beta = 0.9
results = DataFrame(filter(row -> row.alpha == alpha && row.beta == beta, eachrow(raw_results)))

# metric_fn, metric_name, clims = has_differing_paths, "Suboptimal Path Rate", (0, 1)
# metric_fn, metric_name, clims = relative_skr_diff_positive, "Relative SKR Inefficiency", (0, 1)
metric_fn, metric_name, clims = relative_skr_diff_positive, "Relative SKR Inefficiency", (0, 0.6)
# metric_fn, metric_name, clims = relative_skr_diff_positive_exclude_zero, "Relative SKR Inefficiency", (0, 1)
# metric_fn, metric_name, clims = relative_skr_diff_positive_exclude_zero, "Relative SKR Inefficiency", (0, 0.6)
# metric_fn, metric_name, clims = skr_is_zero, "SKR 0 Rate", nothing

# alg1 = "prefix_bounding"
alg1 = "a_star_with_perfect_coherence"

# alg2, alg2_name = "naive_bfs", "Naive BFS"
# alg2, alg2_name = "naive_kruskal", "Naive Kruskal"
alg2, alg2_name = "naive_dijkstra", "Naive Dijkstra"

# title = "$metric_name: $alg_name"
title = "$metric_name: \\alpha = $alpha, \\beta = $beta"

data = parameter_data(results, metric_fn, alg1, alg2)
p = plot_heatmap(data, title, clims)

##

savefig(p, "plots/parameter-heatmap.pdf")
