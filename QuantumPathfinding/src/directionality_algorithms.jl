using LinearAlgebra
using RepeaterPlacement
using StochasticAD
using Optimisers
using Statistics

"""
Applies an angle-preserving affine transformation to coordinates so that source
is at (-1, 0) and destination is at (1, 0).
"""
function rectify(coordinates::Coordinates, source::Integer, destination::Integer)
    # Here, we disambiguate between RepeaterPlacement.nodes and
    # QuantumNetworkRecipes.nodes.
    nodes = RepeaterPlacement.nodes
    output = copy(coordinates)

    # First, we translate everything so that the midpoint of the source and
    # destination is at the origin.
    begin
        source_coords = nodes(coordinates)[:, source]
        dest_coords = nodes(coordinates)[:, destination]
        midpoint = (source_coords + dest_coords) * 0.5
        output = Coordinates(
            broadcast(-, output.end_node_coordinate_matrix, midpoint),
            broadcast(-, output.repeater_coordinate_matrix, midpoint))
    end

    # Next, we compute the transformation needed to move dest to (1, 0).
    begin
        dest_coords = nodes(coordinates)[:, destination]
        # This implements the complex inverse formula.
        i = [dest_coords[1]; -dest_coords[2]] / (sum(dest_coords .* dest_coords))
        j = [-i[2], i[1]]
        transformation = [i j]
        output = Coordinates(transformation * output.end_node_coordinate_matrix,
                             transformation * output.repeater_coordinate_matrix)
    end

    return output
end

function clustering(coordinates::Coordinates, source::Integer, destination::Integer)
    # Here, we disambiguate between RepeaterPlacement.nodes and
    # QuantumNetworkRecipes.nodes.
    nodes = RepeaterPlacement.nodes
    coordinates = rectify(coordinates, source, destination)
    average_position = sum(nodes(coordinates); dims=2) / size(nodes(coordinates), 2)
    if average_position[1] < 0
        return -1
    else
        return 1
    end
end

function x_median(coordinates::Coordinates, source::Integer, destination::Integer)
    # Here, we disambiguate between RepeaterPlacement.nodes and
    # QuantumNetworkRecipes.nodes.
    nodes = RepeaterPlacement.nodes
    coordinates = rectify(coordinates, source, destination)
    x = coordinates.repeater_coordinate_matrix[1, :]
    if median(x) < 0
        return -1
    else
        return 1
    end
end

function run_model(coordinates::Coordinates, source::Integer, destination::Integer, weights::Vector)
    # TODO implement denominators
    coordinates = rectify(coordinates, source, destination)

    if size(weights, 1) != 3
        throw("Bad weights vector: wrong size")
    end

    x = coordinates.repeater_coordinate_matrix[1, :]
    y = coordinates.repeater_coordinate_matrix[2, :]

    n_points = size(coordinates.repeater_coordinate_matrix, 2)

    logit =
        (x) * weights[1] .+
        (x .* x .* x) * weights[2] .+
        (x .* y .* y) * weights[3]
    
    logit = sum(logit)

    logit /= n_points

    return exp(logit) / (exp(logit) + 1)

end

function get_algorithm_from_weights(weights::Vector)
    return (coordinates::Coordinates, source::Integer, destination::Integer) ->
        run_model(coordinates, source, destination, weights) > 0.5 ? 1 : -1
end

"""
test_cases should be an iterable of Tuple{Coordinates, Number}
"""
function train_model(test_cases)
    function cost(weights::Vector)
        total_cost = 0
        for (feature::Coordinates, label::Number) in test_cases
            prediction = run_model(feature, 1, 2, weights)
            if label == 1
                total_cost -= log(prediction)
            elseif label == -1
                total_cost -= log(1 - prediction)
            end
            # cases labeled zero are thrown out, since they do not affect end
            # accuracy.
        end
        return total_cost
    end

    initial_weights = [0.0 ; 0.0 ; 0.0]
    model = StochasticAD.StochasticModel(cost, initial_weights)

    o = Adam(0.1)
    s = Optimisers.setup(o, model)
    for i in 1:1000
        println("=== weights ===")
        println(model.p)
        println("=== total_cost ===")
        println(cost(model.p))
        Optimisers.update!(s, model, StochasticAD.stochastic_gradient(model))
    end

    return model.p
end
