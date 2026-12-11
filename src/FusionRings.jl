module FusionRings

using Oscar, JSON, Base.Threads, Accessors
using LinearAlgebra: eigen, eigvals, diag, norm
using ProgressMeter
using UUIDs
using Pkg
using Pkg.Artifacts

import Oscar:
  multiplication_table,
  is_commutative,
  rank,
  multiplicity,
  group,
  upper_central_series,
  is_nilpotent,
  tensor_product,
  automorphism_group,
  is_simple,
  is_integral
import Base: sort, names

include("general_functions.jl")
include("structs.jl")
include("formatting_and_printing.jl")
include("creation.jl")
include("properties.jl")
include("operations.jl")
include("import_data.jl")
include("categorifiability_criteria.jl")

export qqb_dict, fusion_ring_list, frl, fusion_ring_dict, frd, from_anyonwiki_code, fawc

"""Internal helper: ensure ring lookup dictionary has been initialized."""
function _ensure_frd_initialized()
  isdefined(@__MODULE__, :frd) ||
    error("FusionRings data not initialized (frd is undefined).")
  frd isa Dict || error("frd is defined but not a Dict).")
  return nothing
end

function is_optimized_db()
  datadir = joinpath(@__DIR__, "data")
  return ""
end

"""
    from_anyonwiki_code(r, m, nnsd, i) -> FusionRing
    from_anyonwiki_code(v::AbstractVector{<:Integer}) -> FusionRing

Lookup a stored fusion ring by its AnyonWiki code `[r, m, nnsd, i]`.
This requires package data to be loaded (normally happens during `__init__`).
"""
function from_anyonwiki_code(r::Integer, m::Integer, nnsd::Integer, i::Integer)
  _ensure_frd_initialized()
  !haskey(frd, [r, m, nnsd]) && error("code not found in database")
  !haskey(frd[[r, m, nnsd]], i) && error("code not found in database")

  return frd[[r, m, nnsd]][i]
end

export from_uuid

function from_uuid(s::String)
  !haskey(uuid_dict, s) && error("uuid not found")

  return uuid_dict[s]
end

function from_anyonwiki_code(v::AbstractVector{<:Integer})
  _ensure_frd_initialized()
  length(v) == 4 || error("anyonwiki_code expects a vector of 4 integers.")
  r, m, nnsd, i = Int.(collect(v))
  return from_anyonwiki_code(r, m, nnsd, i)
end

const fawc = from_anyonwiki_code
const awc  = anyonwiki_code
#changed: instead of storing generated cache in source directory store inside julia
#user depot by default
#cache K = (cache format version, artifact tree hash, oscar version)
"""
    _qqb_cache_root(artifact_id, oscar_version; base_directory=nothing)

Return the directory for an algebraic number cache associated
with a particular artifact and OSCAR version.
"""
function _qqb_cache_root(
    artifact_id::AbstractString,
    oscar_version;
    base_directory = nothing
)
    if isnothing(base_directory)
        if haskey(ENV, "FUSIONRINGS_CACHE_DIR")
            base_directory = ENV["FUSIONRINGS_CACHE_DIR"]
        else
            base_directory = joinpath(first(DEPOT_PATH), "fusionrings")
        end
    end

    isempty(base_directory) &&
        throw(ArgumentError("Cache directory cannot be empty"))

    return joinpath(
        abspath(base_directory),
        "cache-v1",
        artifact_id,
        "oscar-$(oscar_version)"
    )
end


#changed: added cache validation helper
"""
    _qqb_cache_complete(directory, ids)

Check whether the cache directory contains a file for every
required algebraic number identifier.

Additional cached numbers are permitted.
"""
function _qqb_cache_complete(
    directory::AbstractString,
    ids
)::Bool

    isdir(directory) || return false

    return all(
        id -> isfile(joinpath(directory, id * ".mrdi")),
        ids
    )
end


function __init__()
  # GLOBAL VARIABLES
  global QQb     = algebraic_closure(QQ)
  global QQab, ζ = abelian_closure(QQ)


  fusionrings_data_path       = joinpath( artifact"FusionRings", "FusionRings" )
  algebraic_numbers_data_path = joinpath( artifact"AlgebraicNumbers", "AlgebraicNumbers" )

  # IMPORT FUSION RINGS
  is_fr_data_file( s::String ) = s[1:4] == "mult" && s[end-4:end] == ".json"
  fr_filenames = filter( is_fr_data_file, readdir(fusionrings_data_path) )

  global fusion_ring_list =
    vcat([ import_rings(joinpath(fusionrings_data_path, fn)) for fn in fr_filenames ]...);

  global frl = fusion_ring_list

  global uuid_dict = Dict(uuid(r) => r for r in frl)

  # for unknown rings, the rank, mult, and nnsd can
  # be determined quickly. We will group the known fusion rings by
  # those properties so its faster to identify unknown rings.
  grouped_by_first3 = Dict{Vector{Int64}, Vector{FusionRing}}()
  for ring in frl
    key = (ring.anyonwiki_code)[1:3]
    if !haskey(grouped_by_first3, key)
      grouped_by_first3[key] = FusionRing[]
    end
    push!(grouped_by_first3[key], ring)
  end

  fourth_to_dict(v::Vector{FusionRing}) = Dict((r.anyonwiki_code)[4] => r for r in v)

  global fusion_ring_dict = Dict(k => fourth_to_dict(v) for (k, v) in grouped_by_first3)

  global frd = fusion_ring_dict

  # CHECK IF FIRST TIME USING PACKAGE

  #split number data in separate files
  # these will be loaded on demand rather than all at the same time.
artifacts_file = joinpath(
    @__DIR__, "..", "Artifacts.toml"
)

number_artifact_hash = Pkg.Artifacts.artifact_hash(
    "AlgebraicNumbers",
    artifacts_file
)

isnothing(number_artifact_hash) &&
    error("AlgebraicNumbers artifact is not defined")

global datadir = _qqb_cache_root(
    string(number_artifact_hash),
    Base.pkgversion(Oscar)
)

  splitdatapath = joinpath(datadir, "split_number_data")
ids = Oscar.load(
    joinpath(algebraic_numbers_data_path, "qqb_ids.mrdi")
)
if !_qqb_cache_complete(splitdatapath, ids)
    println("Dataset of algebraic numbers not yet optimized. Optimizing for future use.")
    # Create directory for numbers
    mkpath(splitdatapath)

    println("Importing algebraic numbers.")
    # Import qqb numbers from big files
    qqb_nums = begin
      nums = Oscar.load(joinpath(algebraic_numbers_data_path, "qqb_vals.mrdi"))

      [(ids[i], nums[i]) for i in 1:length(ids)]
    end

    println()
    # Export qqb numbers
    function exportnum(tuple)
      path = joinpath(datadir, "split_number_data/", tuple[1]*".mrdi")
      return Oscar.save(path, tuple[2])
    end

    @showprogress desc="Exporting numbers separately." dt = 0.5 for num in qqb_nums
      exportnum(num)
    end
    println("Dataset is optimized.")
  end

  # qqb_dict starts empty and grows on demand
  global qqb_dict = Dict{String, QQBarFieldElem}()

end

end
