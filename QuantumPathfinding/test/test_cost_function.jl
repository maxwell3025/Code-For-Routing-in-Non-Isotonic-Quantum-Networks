coherence_time = 10.
link_fidelity = .99
attenuation = .2
num_samples = 100
cutoff_times = [nothing, Inf, 10.]
function kwargs(cutoff_time, include_num_samples=true)
    dict = Dict(
        :coherence_time => coherence_time,
        :link_fidelity => link_fidelity,
        :cutoff_time => cutoff_time,
        :attenuation => attenuation,
    )
    if include_num_samples
        dict[:num_samples] = num_samples
    end
    dict
end

@testset "cost function validity for different cutoff times" begin
    p = Path([1, 2, 3], [30., 30.])
    for cutoff_time in cutoff_times
        chain = depolarizing_swapasap_chain(p; kwargs(cutoff_time, false)...)
        @test chain isa ChainRecipe
        @test QuantumNetworkRecipes.num_nodes(chain) == 3
        skr, skr_error = depolarizing_swapasap_secret_key_rate(p; kwargs(cutoff_time)...)
        @test skr isa Float64
        @test skr_error isa Float64
        @test skr > 0.
        @test skr_error > 0.
        cost_fct = create_depolarizing_swapasap_cost_function(;kwargs(cutoff_time)...)
        @test cost_fct isa Function
        cost, extra_info = cost_fct(p)
        @test cost isa Float64
        @test cost < 0.
        @test extra_info isa Dict
        @test isempty(extra_info)
    end
end

@testset "cost function extra info validity" begin
    p = Path([1, 2, 3], [30., 30.])
    cost_fct = create_depolarizing_swapasap_cost_function(;return_extra_info=true,
        kwargs(nothing)...)
    cost, extra_info = cost_fct(p)
    @test extra_info[:secret_key_rate] == -cost
    @test extra_info[:werner_parameter] isa Float64
    @test extra_info[:generation_duration] isa Float64
    @test extra_info[:rate] isa Float64
    @test extra_info[:end_to_end_fidelity] isa Float64
    cost, dict = cost_fct(p; return_extra_info=false)
    @test isempty(dict)
end

# test if positive_skr_only parameter was correctly implemented
@testset "positive_skr_only parameter" begin
    link_fidelity = 0.5
    p = Path([1, 2], [1.])
    @test depolarizing_swapasap_secret_key_rate(p; link_fidelity=link_fidelity,
        coherence_time=Inf, positive_skr_only=false)[1] < 0.
    @test depolarizing_swapasap_secret_key_rate(p; link_fidelity=link_fidelity,
        coherence_time=Inf, positive_skr_only=true)[1] == 0.
    for (positive_skr_only, return_extra_info) in zip([true, false], [true, false])
        cost_fct = create_depolarizing_swapasap_cost_function(;link_fidelity=link_fidelity,
            coherence_time=Inf, positive_skr_only=positive_skr_only,
            return_extra_info=return_extra_info)
        cost, extra_info = cost_fct(p)
        if positive_skr_only
            @test cost == 0
        else
            @test cost > 0
        end
        if return_extra_info
            @test extra_info[:secret_key_rate] == -cost
        end
    end
end

@testset "effect of noise parameters" begin
    p = Path([1, 2, 3], [30., 30.])

    # no noise
    perfect_cost_fct = create_depolarizing_swapasap_cost_function(;coherence_time=Inf,
        link_fidelity=1., num_samples=1000, return_extra_info=true)
    perfect_cost, perfect_dict = perfect_cost_fct(p)
    @test perfect_dict[:rate] == perfect_dict[:secret_key_rate]
    @test perfect_dict[:end_to_end_fidelity] == 1.
    @test perfect_dict[:end_to_end_fidelity_error] == 0.

    # only memory decoherence
    cost_fct_with_decoherence =
        create_depolarizing_swapasap_cost_function(;coherence_time=.1, link_fidelity=1.,
            num_samples=1000, return_extra_info=true)
    cost_with_decoherence, dict_with_decoherence = cost_fct_with_decoherence(p)
    @test cost_with_decoherence > perfect_cost
    @test dict_with_decoherence[:end_to_end_fidelity] < 1.
    @test dict_with_decoherence[:secret_key_rate] < dict_with_decoherence[:rate]

    # only imperfect links
    cost_fct_with_imperfect_links =
        create_depolarizing_swapasap_cost_function(;coherence_time=Inf, link_fidelity=.9,
            num_samples=1000, return_extra_info=true)
    cost_with_imperfect_links, dict_with_imperfect_links = cost_fct_with_imperfect_links(p)
    @test cost_with_imperfect_links > perfect_cost
    @test dict_with_imperfect_links[:end_to_end_fidelity] < 1.
    @test dict_with_imperfect_links[:secret_key_rate] < dict_with_imperfect_links[:rate]
end

@testset "effect of end-node decoherence" begin
    p = Path([1, 2, 3], [30., 30.])
    cost_fct_with_end_node_decoherence =
        create_depolarizing_swapasap_cost_function(;coherence_time=.1, link_fidelity=1.,
        decohere_end_nodes=true, num_samples=10_000, return_extra_info=true)
    cost_with_end_node_decoherence, dict_with_end_node_decoherence =
        cost_fct_with_end_node_decoherence(p)

    cost_fct_without_end_node_decoherence =
        create_depolarizing_swapasap_cost_function(;coherence_time=.1, link_fidelity=1.,
            decohere_end_nodes=false, num_samples=10_000, return_extra_info=true)
    cost_without_end_node_decoherence, dict_without_end_node_decoherence =
        cost_fct_without_end_node_decoherence(p)

    @test cost_with_end_node_decoherence > cost_without_end_node_decoherence
    @test dict_with_end_node_decoherence[:end_to_end_fidelity] <
        dict_without_end_node_decoherence[:end_to_end_fidelity]
end

@testset "effect of synchronize_durations parameter" begin
    cost_fct_with_synchronized_durations =
        create_depolarizing_swapasap_cost_function(;coherence_time=.3, link_fidelity=.99,
            synchronize_durations=true, decohere_end_nodes=false,
            num_samples=300_000, return_extra_info=true)
    cost_fct_without_synchronized_durations =
        create_depolarizing_swapasap_cost_function(;coherence_time=.3, link_fidelity=.99,
            synchronize_durations=false, decohere_end_nodes=false, 
            num_samples=300_000, return_extra_info=true)
    create_chain_with_synchronized_durations = p ->
        depolarizing_swapasap_chain(p; coherence_time=.3, link_fidelity=.99,
            synchronize_durations=true)
    create_chain_without_synchronized_durations = p ->
        depolarizing_swapasap_chain(p; coherence_time=.3, link_fidelity=.99,
            synchronize_durations=false)

    # all links same length: should be no difference between synced and not synced
    p_sym = Path([1, 2, 3], [30., 30.])
    cost_synchronized_sym, _ =
        cost_fct_with_synchronized_durations(p_sym)
    cost_nonsynchronized_sym, _ =
        cost_fct_without_synchronized_durations(p_sym)
    @test cost_synchronized_sym ≈ cost_nonsynchronized_sym atol=10
    chain_sync_sym = create_chain_with_synchronized_durations(p_sym)
    chain_nosync_sym = create_chain_without_synchronized_durations(p_sym)
    @test attempt_duration.(edges(chain_sync_sym)) ==
        attempt_duration.(edges(chain_nosync_sym)) ==
            fill(30. / 200_000., 2)

    # path with large difference: synced should lead to lower rate but higher fidelity
    # for this particular path, that combines into a higher secret key rate
    p_asym = Path([1, 2, 3, 4], [20., 70., 20.])
    cost_synchronized_asym, dict_synchronized_asym =
        cost_fct_with_synchronized_durations(p_asym)
    cost_nonsynchronized_asym, dict_nonsynchronized_asym =
        cost_fct_without_synchronized_durations(p_asym)
    @test cost_synchronized_asym < cost_nonsynchronized_asym
    @test dict_synchronized_asym[:end_to_end_fidelity] >
        dict_nonsynchronized_asym[:end_to_end_fidelity]
    @test dict_synchronized_asym[:rate] < dict_nonsynchronized_asym[:rate]
    chain_sync_asym = create_chain_with_synchronized_durations(p_asym)
    chain_nosync_asym = create_chain_without_synchronized_durations(p_asym)
    @test attempt_duration.(edges(chain_sync_asym)) == fill(70. / 200_000., 3)
    @test attempt_duration.(edges(chain_nosync_asym)) == [20. / 200_000., 70. / 200_000.,
        20. / 200_000.]
end

@testset "cost function in pathfinding" begin
    # test the cost function also works with path finding algorithms
    # (this is a bit of an integration test)
    coordinates = Coordinates()
    coordinates = add_end_node(coordinates, [0., 0.])
    coordinates = add_end_node(coordinates, [50., 0.])
    coordinates = add_repeater(coordinates, [25., 0.])
    cost_fct = create_depolarizing_swapasap_cost_function(;coherence_time=1.,
        link_fidelity=0.99, attenuation=0.2, num_samples=1000)
    best_path, cost = path_finding_through_enumeration(cost_fct, build_graph(coordinates), 1, 2)
    @test best_path isa Path
    @test cost isa Float64
end
