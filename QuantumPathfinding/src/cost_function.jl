"""
    depolarizing_swapasap_chain(p::Path; coherence_time=10., link_fidelity=.96,
        cutoff_time=nothing, attenuation=.2, decohere_end_nodes=false,
        synchronize_durations=true)

Make a network recipe for a chain with depolarizing memories from a path.

# Arguments
- `p::Path`: The network path for which to create a recipe.
- `coherence_time`: The coherence time of the memories in seconds.
    A shorter coherence time means that quantum memories are more noisy.
- `link_fidelity`: The fidelity of the elementary links in the network.
    When entangled states are created between neighboring nodes, they start out with
    this fidelity (though the fidelity will subsequently degrade if the state needs to be
    stored in noisy quantum memory).
    A higher fidelity means less noise; a fidelity of one means no noise, while a fidelity
    of 1/4 corresponds to a maximally mixed state.
- `cutoff_time=nothing`: Maximum time repeaters will store a qubit in their memory [s].
    When a qubit is stored longer than this time at an individual repeater, is is discarded
    to prevent too much noise from accumulating. Will reduce the rate at which entanglement
    is produced, and setting  a small cutoff time can result in simulations becoming much
    slower. Having `nothing` is slightly different from having `Inf`, as the former will
    restart the chain entirely after entanglement is generated, while the latter will store
    entangled states between rounds of entanglement generation.
- `attenuation=.2`: The attenuation of the fiber [dB/km].
- `decohere_end_nodes=false`: Whether the end nodes also have noisy quantum memories.
    If false, the end nodes are assumed to have perfect quantum memories.
    If true, they hold on to their entangled qubits until end-to-end entanglement has
    been successfully created.
- `synchronize_durations=true`: Whether to synchronize the entanglement generation
    attempt durations over all links in the path. When false, the attempt duration for
    each link is given by the communication delay over that link (i.e., the length of the
    link divided by the speed of light in fiber, taken to be 200,000 km/s).
    When true, the attempt durations over all links are set to the maximum of the attempt
    durations over the individual links. This can sometimes improve performance by reducing
    average qubit storage times.
"""
function depolarizing_swapasap_chain(p::Path; coherence_time, link_fidelity,
        cutoff_time=nothing, attenuation=.2, decohere_end_nodes=false,
        synchronize_durations=true)
    isempty(p) && throw(ArgumentError("Path must contain at least two nodes."))
    end_node_coherence_time = decohere_end_nodes ? coherence_time : Inf
    end_nodes =
        fill(SimpleNode(NodeWithMemory{DepolarizingMemory}(end_node_coherence_time)), 2)
    repeater_nodes =
        fill(SimpleNode(NodeWithMemory{DepolarizingMemory}(coherence_time)), length(p) - 1)
    nodes = [end_nodes[1]; repeater_nodes; end_nodes[2]]
    attempt_durations = p.lengths ./ 200_000.  # speed of light in fiber ~200,000 km/s
    synchronize_durations && (attempt_durations .= maximum(attempt_durations))
    edges =
        SimpleHeraldedRecipe{WernerState}.(
            SimpleHeraldedPhysical.(
                p.lengths,
                10 .^ (-attenuation * p.lengths / 10),
                attempt_durations,
                link_fidelity
            )
        )
    isnothing(cutoff_time) && return ChainRecipe(edges, nodes, SwapASAPRestartPerState())
    ChainRecipe(edges, nodes, SwapASAPWithCutoff(LocalCutoffProtocol(cutoff_time)))
end

"""
    depolarizing_swapasap_secret_key_rate(p::Path; coherence_time, link_fidelity,
        cutoff_time=nothing, attenuation=.2, positive_skr_only=true,
        decohere_end_nodes=false, synchronize_durations=true, num_samples=10_000)

Evaluate the secret-key rate corresponding to `depolarizing_swapasap_chain()` by simulating
generating `num_samples` entangled states between the end nodes of the chain.
Secret-key rate can be negative at high noise levels if `positive_skr_only` is false.
"""
function depolarizing_swapasap_secret_key_rate(p::Path; coherence_time, link_fidelity,
        cutoff_time=nothing, attenuation=.2, positive_skr_only=true,
        decohere_end_nodes=false, synchronize_durations=true, num_samples=10_000)
    recipe = depolarizing_swapasap_chain(p; coherence_time=coherence_time,
        link_fidelity=link_fidelity, cutoff_time=cutoff_time, attenuation=attenuation,
        decohere_end_nodes=decohere_end_nodes, synchronize_durations=synchronize_durations)
    skr_bb84(recipe, Sampling(num_samples), positive_skr_only)
end

"""
    create_depolarizing_swapasap_cost_function(;coherence_time, link_fidelity,
        cutoff_time=nothing, attenuation=.2, positive_skr_only=true,
        decohere_end_nodes=false, synchronize_durations=true, num_samples=10_000,
        return_extra_info=false)

Create a cost function based on `depolarizing_swapasap_secret_key_rate()` that can be used
in pathfinding.

A higher cost indicates a worse path; the cost is simply minus the secret-key rate and is
hence bounded by 0 from above.
The cost function takes a path and returns both the cost and a dictionary.
The parameter `return_extra_info` determines whether the dictionary contains extra
information about the performance of the path such as its fidelity and rate (throughput).
This parameter can be passed directly to the cost function.
The value that the parameter is given in this constructor will be the default value.

Secret-key rate can be negative (and hence cost positive) at high noise levels if
`positive_skr_only` is false.
"""
function create_depolarizing_swapasap_cost_function(;coherence_time, link_fidelity,
        cutoff_time=nothing, attenuation=.2, positive_skr_only=true,
        decohere_end_nodes=false, synchronize_durations=true, num_samples=10_000,
        return_extra_info=false)
    """
        cost_function(p::Path; return_extra_info=return_extra_info, kwargs...)

    The cost of a path that is the negative of the secret-key rate when used as a
    swap-asap repeater chain, evaluated using a numerical model assuming depolarizing noise.

    Returns both the cost and a dictionary.
    In case `return_extra_info` is true, the dictionary contains extra information about
    the performance of the path such as its fidelity and rate (throughput).
    Otherwise the dictionary is empty.
    """
    function cost_function(p::Path; return_extra_info=return_extra_info, kwargs...)
        chain = depolarizing_swapasap_chain(p;
            coherence_time=coherence_time, link_fidelity=link_fidelity,
            cutoff_time=cutoff_time, attenuation=attenuation,
            decohere_end_nodes=decohere_end_nodes,
            synchronize_durations=synchronize_durations)
        skr, extra_info = evaluate_chain(chain;
            positive_skr_only=positive_skr_only, num_samples=num_samples,
            return_extra_info=return_extra_info, kwargs...)
        -skr, extra_info
    end
end

"""
    evaluate_chain(chain::ChainRecipe; positive_skr_only=true,
        num_samples=10_000, return_extra_info=false, kwargs...)

Determine the secret-key rate of a swap-asap depolarizing ChainRecipe through Monte Carlo
methods. Can also return a dictionary with extra information about the chain's performance.
"""
function evaluate_chain(chain::ChainRecipe; positive_skr_only=true,
        num_samples=10_000, return_extra_info=false, kwargs...)
    if !return_extra_info
        skr, _ = skr_bb84(chain, Sampling(num_samples), positive_skr_only)
        return skr, Dict()
    end
    samples = QuantumNetworkRecipes.sample_link_durations(chain, num_samples)
    werner_param, werner_param_error =
        QuantumNetworkRecipes.werner_parameter(chain, Sampling(num_samples), samples)
    t, t_error = generation_duration(chain, Sampling(num_samples), samples)
    qber = (1 - werner_param) / 2
    fidelity, fidelity_error = QuantumNetworkRecipes.fidelity_from_werner_parameter(
        werner_param, werner_param_error)
    rate = 1 / t
    rate_error = t_error / t^2
    qber_error = werner_param_error / 2
    skr, skr_error =
        QuantumNetworkRecipes._skr_bb84(qber, qber_error, qber, qber_error, t, t_error,
            positive_skr_only)
    extra_info = Dict{Symbol, Any}(
        :secret_key_rate => skr,
        :secret_key_rate_error => skr_error,
        :werner_parameter => werner_param,
        :werner_parameter_error => werner_param_error,
        :end_to_end_fidelity => fidelity,
        :end_to_end_fidelity_error => fidelity_error,
        :generation_duration => t,
        :generation_duration_error => t_error,
        :rate => rate,
        :rate_error => rate_error
    )
    skr, extra_info
end