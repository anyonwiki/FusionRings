# Script to update Artifacts.toml file
# !!! Need to have git installed and web access for this to work !!!

using Pkg.Artifacts
using Pkg.PlatformEngines: unpack
using Downloads
using SHA

# path to artifacts toml in project root
atfn = joinpath( @__DIR__ , "Artifacts.toml" )


# when running script we want the data to come from newest commit
# updated: 
# use case: if we want to refer to a specific change
## Retrieve the latest database revision
# julia --project=. generate_artifacts.jl
## Retrieve a specific database revision
# julia --project=. generate_artifacts.jl badbfe299dd533c12a84e817f5890059705e0a3c
repo   = "anyonwiki/AnyonWikiDatabase"
branch = "main"

ref = if isempty(ARGS)
    (String ∘ first ∘ split)(
        read(
            `git ls-remote https://github.com/$repo.git refs/heads/$branch`,
            String
        )
    )
else
    only(ARGS)
end

@info "Generating artifacts" repo ref

tarballs = [
    "FusionRings"      => "AlgebraicStructures/FusionRings.tar.gz",
    "AlgebraicNumbers" => "SupportingData/AlgebraicNumbers.tar.gz"
]

function bind_tarball!( atfn, name, pth )
    url = "https://raw.githubusercontent.com/$repo/$ref/$pth"

    mktempdir() do tmp 
        tarball = joinpath( tmp, basename( pth) )
        @info "Downloading $name" url
        Downloads.download(url,tarball)    

        tb_hash = (bytes2hex ∘ sha256 ∘ open)(tarball)
        
        up(dir)   = unpack( tarball, dir ) 
        tree_hash = create_artifact(up)

        bind_artifact!(
            atfn, name, tree_hash;
            download_info = [ ( url, tb_hash ) ],
            force = true
        )
        @info "Bound $name" tree_hash tb_hash
    end
end

#changed: prev each iteration independently modifies Artifacts.toml
#now both artifact bindings prepared unsuccessfully before replacing Artifacts.toml
mktempdir(dirname(atfn)) do tmp
    staged_atfn = joinpath(tmp, "Artifacts.toml")

    if isfile(atfn)
        cp(atfn, staged_atfn)
    end

    for (name, path) in tarballs
        bind_tarball!(staged_atfn, name, path)
    end

    mv(staged_atfn, atfn; force = true)
end
#updated bindings prepared in tmp file
#if either download fails, og artifact declarations do not change
