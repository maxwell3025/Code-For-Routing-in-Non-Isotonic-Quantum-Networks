module Plotting

export plot_results

using Plots, Statistics, DataFrames, Colors

MARKER_OPTIONS = [
    :circle,
    :rect,
    :diamond,
    :hexagon,
    # :cross,
    # :xcross,
    :utriangle,
    :dtriangle,
    # :rtriangle,
    # :ltriangle,
    :pentagon,
    :heptagon,
    :octagon,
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

"""
Plot benchmark results with error bars for specific configurations.

Arguments:
- `results`: Data frame of results from `run_benchmarks`.
- `x_key`: The key to use for the x-axis.
- `y_key`: The key to use for the y-axis.
- `group_keys`: A vector of keys along which the results will be grouped.
- `xlabel`: Label for the x-axis.
- `ylabel`: Label for the y-axis. Also used for the title.
- `stable_measures`: Whether to use median/IQR (true) or mean/std
  (false). Defaults to false.

        # # For exact
        # legend = y_key == "function_calls" ? :right :
        #          # y_key == "skr_deficit" ? (;ylims=[0, 20]) :
        #          y_key == "time_per_call" ? :topright :
        #          y_key == "deficit_ratio" ? :bottomright :
        #          :right
Returns: Plot object.
"""
function plot_results(results, x_key::String, y_key::String, group_keys::Vector{String}, xlabel::String, ylabel::String, hash::String, stable_measures::Bool = false)
    groups = groupby(results, group_keys, sort=true)

    # The commit hash might look better below the plot, but putting it in the title was easier
    p = plot(title="$ylabel", xlabel=xlabel, ylabel=ylabel, legend=:topleft)

    marker_index = 0
    for line_data in groups
        line_key = [first(line_data)[key] for key in group_keys]

        plot_x = []
        plot_y = []
        plot_yerr = []

        points = groupby(line_data, x_key)
        for point_data in points
            x = first(point_data)[x_key]
            y_values = point_data[:, y_key]
            if !isempty(y_values)
                y = stable_measures ? median(y_values) : mean(y_values)
                yerr = (stable_measures
                            ? (quantile(y_values, 0.75) - quantile(y_values, 0.25)) / sqrt(length(y_values))
                            : std(y_values) / sqrt(length(y_values)))
                push!(plot_x, x)
                push!(plot_y, y)
                push!(plot_yerr, yerr)
            end
        end

        # TODO ugly cutout logic
        ylims = y_key == "function_calls" ? (;ylims=[0, 500]) :
                # y_key == "skr_deficit" ? (;ylims=[0, 20]) :
                y_key == "time_per_call" ? (;ylims=[0, Inf]) :
                y_key == "deficit_ratio" ? (;ylims=[0, Inf]) :
                (;)

        # # For all
        legend = y_key == "function_calls" ? :right :
                 y_key == "time_per_call" ? :bottomright :
                 y_key == "deficit_ratio" ? :none :
                 :right

        # For exact
        # legend = y_key == "function_calls" ? :right :
        #          y_key == "time_per_call" ? :topright :
        #          y_key == "deficit_ratio" ? :topright :
        #          :right

        label = join(["$value" for (key, value) in zip(group_keys, line_key)], ", ")
        marker = MARKER_OPTIONS[marker_index % length(MARKER_OPTIONS) + 1]
        marker_index += 1

        linestyle = LINESTYLE_OPTIONS[marker_index % length(LINESTYLE_OPTIONS) + 1]
        linewidth = marker_index >= 5 ? 1 : 1.5

        hue = marker_index / length(groups) * 360

        plot!(
            p,
            plot_x,
            plot_y;
            label=label,
            ribbon=plot_yerr,
            fillalpha = 0.15,
            # marker=marker,
            # markersize=2,
            # markerstrokewidth=0,
            background_color=:transparent,
            seriescolor=HSV(hue , 1, 0.8),
            linestyle=linestyle,
            linewidth=linewidth,
            legend=legend,
            foreground_color_legend = nothing,
            dpi=500,
            ylims...,
        )
        # plot!(
        #     p,
        #     plot_x,
        #     plot_y;
        #     yerror=plot_yerr,
        #     label=label,
        #     marker=marker,
        #     markersize=2,
        #     markerstrokewidth=0,
        #     # markerstrokealpha=0,
        #     linestyle=:solid,
        #     legend=:right,
        #     ylims...,
        # )
        # plot!(
        #     p,
        #     plot_x,
        #     plot_y;
        #     # yerror=plot_yerr,
        #     ribbon=plot_yerr,
        #     fillalpha = 0.35,
        #     label=label,
        #     # marker=:circle,
        #     # markersize=2,
        #     # markerstrokewidth = 0,
        #     linestyle=:solid,
        #     legend=:right,
        #     ylims...,
        # )
    end
    p
end

end
