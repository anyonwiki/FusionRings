@testset "Import / export" begin
  #TODO: changes to import/export tests:
  #Added reference tests for mttojs and FusionRings.ring_to_dict
  #Used multiplication-table outputs from:
  #tensor_product_tables.json
  #to build FusionRing objects, export them to temporary JSON files, import them back, and compare multiplication tables.
  #For full multiplication tables, replaced ordinary check_equal with:
  #check_equal_tensor
  #Used creation/zn_tables.json
  #to verify that Anyonica-style nested multiplication tables can be decoded with:
  #mtfromjs(Dict("mult_tab" => ...))
  #Used rings from:fpdim.json
  #to check:
  #from_qqb_id(qqb_id(fpdim(r))) == fpdim(r)
  #Uses Anyonica multiplication tables from:
  #zn_tables.json
  #to build rings and check:

  #mttojs(r)
  #FusionRings.ring_to_dict(r)
  #mtfromjs(FusionRings.ring_to_dict(r))

  # ============================================================
  # QQBar ID helpers
  # ============================================================

#Changed: AI proposed assisted import/export tests
  @testset "Algebraic number cache validation" begin

  maybe_testset("basic", "Cache completeness") do

    mktempdir() do directory

      ids = ["a", "b", "c"]
      cache = joinpath(directory, "cache")

      # Test 1: Cache directory does not exist
      @test !FusionRings._qqb_cache_complete(cache, ids)

      mkpath(cache)

      # Test 2: Empty cache
      @test !FusionRings._qqb_cache_complete(cache, ids)

      # Test 3: Incomplete cache
      touch(joinpath(cache, "a.mrdi"))
      touch(joinpath(cache, "b.mrdi"))

      @test !FusionRings._qqb_cache_complete(cache, ids)

      # Test 4: Correct file count, incorrect identifiers
      touch(joinpath(cache, "d.mrdi"))

      @test length(readdir(cache)) == length(ids)
      @test !FusionRings._qqb_cache_complete(cache, ids)

      # Test 5: Directory with an expected filename
      mkpath(joinpath(cache, "c.mrdi"))

      @test !FusionRings._qqb_cache_complete(cache, ids)

      rm(joinpath(cache, "c.mrdi"))

      # Test 6: All required files present
      touch(joinpath(cache, "c.mrdi"))

      @test FusionRings._qqb_cache_complete(cache, ids)

      # Test 7: Additional cached algebraic numbers
      touch(joinpath(cache, "e.mrdi"))

      @test FusionRings._qqb_cache_complete(cache, ids)

      # Test 8: Required file removed from complete cache
      rm(joinpath(cache, "b.mrdi"))

      @test !FusionRings._qqb_cache_complete(cache, ids)

    end
  end
end

#added: AI proposed assisted regression tests for caching location
@testset "Algebraic number cache location" begin

  maybe_testset("basic", "Cache namespace isolation") do

    mktempdir() do directory

      cache1 = FusionRings._qqb_cache_root(
        "artifact_a", v"1.7.3";
        base_directory = directory
      )

      cache2 = FusionRings._qqb_cache_root(
        "artifact_a", v"1.7.3";
        base_directory = directory
      )

      cache3 = FusionRings._qqb_cache_root(
        "artifact_b", v"1.7.3";
        base_directory = directory
      )

      cache4 = FusionRings._qqb_cache_root(
        "artifact_a", v"1.8.0";
        base_directory = directory
      )

      # Same artifact and OSCAR version
      @test cache1 == cache2

      # Different artifact revision
      @test cache1 != cache3

      # Different OSCAR version
      @test cache1 != cache4

      # Expected directory structure
      @test cache1 == joinpath(
        abspath(directory),
        "cache-v1",
        "artifact_a",
        "oscar-1.7.3"
      )

      # Path construction does not create directories
      @test !ispath(cache1)

      # Environment override
      withenv("FUSIONRINGS_CACHE_DIR" => directory) do

        @test FusionRings._qqb_cache_root(
          "artifact_a", v"1.7.3"
        ) == cache1

      end

    end
  end
end

  @testset "qqb_id / from_qqb_id" begin
    maybe_testset("basic", "1. basic construction") do
      r = zn_fusion_ring(2)
      d = fpdim(r)
      s = qqb_id(d)

      check_true(
        s isa AbstractString, "qqb_id(fpdim(zn_fusion_ring(2))) did not return a string"
      )
      return check_false(
        isempty(s), "qqb_id(fpdim(zn_fusion_ring(2))) returned an empty string"
      )
    end

    maybe_testset("intermediate", "2. intermediate correctness") do
      r = zn_fusion_ring(2)
      d = fpdim(r)
      s = qqb_id(d)
      d2 = from_qqb_id(s)

      check_equal(
        d2, d, "from_qqb_id(qqb_id(x)) did not recover x for fpdim(zn_fusion_ring(2))"
      )

      ds = fpdims(r)
      ids = qqb_id(ds)
      ds2 = from_qqb_id(Any[ids...])

      check_equal(
        ds2, ds, "from_qqb_id.(qqb_id.(fpdims(r))) did not recover the FP dimensions"
      )

      return mktempdir() do directory
        saved_id = FusionRings.save_qqb_num(d; directory = directory)
        check_equal(saved_id, s, "save_qqb_num did not return the QQBar identifier")
        check_true(
          isfile(joinpath(directory, s*".mrdi")),
          "save_qqb_num did not write to the requested directory",
        )
        return check_equal(
          qqb_dict[s], d, "save_qqb_num did not synchronize the in-memory QQBar cache"
        )
      end
    end

    maybe_testset("reference", "3. reference / Anyonica parity") do
      data = load_anyonica_data("fpdim.json")

      for idx in oracle_case_indices("fpdim.json", data; max_cases = 8)
        r = ring_from_anyonica_code(data["Input"][idx])
        d = fpdim(r)
        s = qqb_id(d)
        d2 = from_qqb_id(s)

        check_equal(
          d2, d, "from_qqb_id(qqb_id(fpdim(r))) failed for Anyonica fpdim.json case $idx"
        )
      end
    end
  end

  # ============================================================
  # Low-level JSON decoding helpers
  # ============================================================

  @testset "low-level JSON decoding helpers" begin
    maybe_testset("basic", "1. basic construction") do
      js_fc = Dict("formal_code" => [2, 1, 0, 7])
      js_mt = Dict("mult_tab" => [[[1, 0], [0, 1]], [[0, 1], [1, 0]]])
      js_tpd = Dict("realizations" => Dict("TensorProduct" => missing))

      check_true(
        FusionRings.fcfromjs(js_fc) isa Vector,
        "FusionRings.fcfromjs did not return a Vector on a basic formal_code input",
      )

      check_true(
        FusionRings.mtfromjs(js_mt) isa Array{Int, 3},
        "FusionRings.mtfromjs did not return an Int 3-tensor on a basic mult_tab input",
      )

      check_true(
        FusionRings.rfromjs(js_tpd) isa Dict,
        "realizations did not return a Dict on an empty decomposition input",
      )
    end

    maybe_testset("intermediate", "2. intermediate correctness") do
      js_fc1 = Dict("formal_code" => [2, 1, 0, 7])
      js_fc2 = Dict("anyonwiki_code" => [3, 1, 2, 9])
      js_fc3 = Dict("formal_code" => Any[])

      check_equal(
        FusionRings.fcfromjs(js_fc1),
        [2, 1, 0, 7],
        "FusionRings.fcfromjs did not decode formal_code correctly",
      )

      check_equal(
        FusionRings.fcfromjs(js_fc2),
        [3, 1, 2, 9],
        "FusionRings.fcfromjs did not decode legacy anyonwiki_code correctly",
      )

      check_equal(
        ismissing(FusionRings.fcfromjs(js_fc3)),
        true,
        "FusionRings.fcfromjs did not return missing on an empty code",
      )

      js_mt = Dict("mult_tab" => [[[1, 0], [0, 1]], [[0, 1], [1, 0]]])
      expected_mt = zeros(Int, 2, 2, 2)
      expected_mt[1, 1, 1] = 1
      expected_mt[1, 2, 2] = 1
      expected_mt[2, 1, 2] = 1
      expected_mt[2, 2, 1] = 1

      check_equal_tensor(
        FusionRings.mtfromjs(js_mt),
        expected_mt,
        "FusionRings.mtfromjs did not reconstruct the expected Z2 multiplication table",
      )

      js_tpd1 = Dict("realizations" => Dict("tensor_product" => missing))
      check_equal(
        ismissing(FusionRings.rfromjs(js_tpd1)["tensor_product"]),
        true,
        "FusionRings.rfromjs did not return missing for missing decomposition list",
      )

      js_tpd2 = Dict("realizations" => Dict("tensor_product" => Vector{String}[]))
      check_equal(
        FusionRings.rfromjs(js_tpd2)["tensor_product"],
        Vector{String}[],
        "FusionRings.rfromjs did not return missing for missing decomposition list",
      )

      js_tpd3 = Dict(
        "realizations" => Dict("tensor_product" => [["uuid1", "uuid2"], ["uuid3"]])
      )
      check_equal(
        FusionRings.rfromjs(js_tpd3)["tensor_product"],
        [["uuid1", "uuid2"], ["uuid3"]],
        "FusionRings.tpdfromjs did not decode direct decomposition data correctly",
      )

      js_legacy_tpd = Dict("realizations" => Dict("TensorProduct" => Any[]))
      check_true(
        haskey(FusionRings.rfromjs(js_legacy_tpd), "tensor_product"),
        "rfromjs did not normalize the legacy TensorProduct key",
      )

      check_true(
        ismissing(FusionRings.afromjs(js_mt)),
        "afromjs did not return missing when automorphism metadata was absent",
      )
      @test_throws ArgumentError FusionRings.mtfromjs(
        Dict("mult_tab" => [[[1, 0]], [[0, 1]]])
      )
      @test_throws ArgumentError FusionRings.chfromjs(
        Dict("characters" => [["one", "two"], ["three"]])
      )
      @test_throws ArgumentError FusionRings.fpdfromjs(
        Dict("frobenius_perron_dimension" => 2)
      )

      js_names = Dict("names" => FusionRings.mscnames(["A", "B"]))
      js_tex_names = Dict("tex_names" => FusionRings.mscnames(["A", "B"]))
      check_equal(
        FusionRings.nfromjs(js_names)["miscellaneous"],
        ["A", "B"],
        "nfromjs did not decode names correctly",
      )
      return check_equal(
        FusionRings.tnfromjs(js_tex_names)["miscellaneous"],
        ["A", "B"],
        "tnfromjs did not decode tex_names correctly",
      )
    end

    maybe_testset("reference", "3. reference / Anyonica parity") do
      # Creation fixtures give raw multiplication-table outputs.
      # This tests that FusionRings.mtfromjs can decode Anyonica-style nested mult_tab data.
      data = load_anyonica_data("zn_tables.json")

      for idx in oracle_case_indices("zn_tables.json", data)
        expected = json_int_3tensor(data["Output"][idx])
        js = Dict("mult_tab" => data["Output"][idx])

        check_equal_tensor(
          FusionRings.mtfromjs(js),
          expected,
          "FusionRings.mtfromjs failed to decode Anyonica zn_tables.json output case $idx",
        )
      end

      # Properties fixtures use formal codes.  This tests both supported keys:
      # formal_code and legacy anyonwiki_code.
      props = load_anyonica_data("is_group_ring.json")

      for idx in oracle_case_indices("is_group_ring.json", props; max_cases = 8)
        code = json_int_vector(props["Input"][idx])

        check_equal(
          FusionRings.fcfromjs(Dict("formal_code" => code)),
          code,
          "FusionRings.fcfromjs failed on formal_code for Anyonica properties case $idx",
        )

        check_equal(
          FusionRings.fcfromjs(Dict("anyonwiki_code" => code)),
          code,
          "FusionRings.fcfromjs failed on anyonwiki_code for Anyonica properties case $idx",
        )
      end
    end
  end

  # ============================================================
  # Misc import-side helpers
  # ============================================================

  @testset "misc import-side helpers" begin
    maybe_testset("basic", "1. basic construction") do
      nothing
    end

    maybe_testset("intermediate", "2. intermediate correctness") do
      check_equal(
        ismissing(FusionRings.ctsfromjs(Dict("categorifications" => nothing))),
        true,
        "FusionRings.ctsfromjs did not return missing when categorifications was nothing",
      )

      # TODO: uncomment once categorifications are given by uuids
      #check_equal(
      #  FusionRings.ctsfromjs(Dict("categorifications" => [[1, 2, 3, 4], [5, 6, 7, 8]])),
      #  [[1, 2, 3, 4], [5, 6, 7, 8]],
      #  "FusionRings.ctsfromjs did not decode categorification codes correctly",
      #)
    end
  end

  # ============================================================
  # Export-side helpers
  # ============================================================

  @testset "export-side helpers" begin
    maybe_testset("basic", "1. basic construction") do
      r = zn_fusion_ring(2)

      check_true(
        FusionRings.mttojs(r) isa Vector,
        "FusionRings.mttojs(zn_fusion_ring(2)) did not return a nested vector",
      )

      check_true(
        FusionRings.fusion_ring_string(r) isa AbstractString,
        "FusionRings.fusion_ring_string(zn_fusion_ring(2)) did not return a string",
      )

      check_true(
        FusionRings.fusion_ring_file_name(r) isa AbstractString,
        "FusionRings.fusion_ring_file_name(zn_fusion_ring(2)) did not return a string",
      )

      return check_true(
        FusionRings.ring_to_dict(r) isa Dict,
        "FusionRings.ring_to_dict(zn_fusion_ring(2)) did not return a Dict",
      )
    end

    maybe_testset("intermediate", "2. intermediate correctness") do
      r = zn_fusion_ring(2)

      expected_mt = [[[1, 0], [0, 1]], [[0, 1], [1, 0]]]
      check_equal(
        FusionRings.mttojs(r),
        expected_mt,
        "FusionRings.mttojs(zn_fusion_ring(2)) did not produce the expected nested representation",
      )

      check_equal(
        FusionRings.missing_to_nothing(missing),
        nothing,
        "missing_to_nothing(missing) was not nothing",
      )

      check_equal(
        FusionRings.missing_to_nothing(5), 5, "missing_to_nothing(5) did not return 5"
      )

      check_equal(
        FusionRings.reim(1.5 + 2.0im),
        [1.5, 2.0],
        "FusionRings.reim(::ComplexF64) did not split real/imag parts correctly",
      )

      check_equal(
        FusionRings.reim(3.0),
        [3.0, 0.0],
        "FusionRings.reim(::Float64) did not produce [x,0.0]",
      )

      mat = ComplexF64[1.0+0.0im 2.0-1.0im; 0.0+3.0im -1.5+0.5im]
      check_equal(
        FusionRings.reim(mat),
        [[[1.0, 0.0], [2.0, -1.0]], [[0.0, 3.0], [-1.5, 0.5]]],
        "FusionRings.reim(::Matrix{ComplexF64}) did not split entries correctly",
      )

      vv = [[1.0+0.0im, 2.0-1.0im], [0.0+3.0im]]
      check_equal(
        FusionRings.reim(vv),
        [[[1.0, 0.0], [2.0, -1.0]], [[0.0, 3.0]]],
        "FusionRings.reim(::Vector{Vector{ComplexF64}}) did not split entries correctly",
      )

      check_true(
        endswith(FusionRings.fusion_ring_file_name(r), ".json"),
        "FusionRings.fusion_ring_file_name(zn_fusion_ring(2)) did not end in .json",
      )

      d = FusionRings.ring_to_dict(r)
      check_true(
        haskey(d, "mult_tab"),
        "FusionRings.ring_to_dict(zn_fusion_ring(2)) did not contain key \"mult_tab\"",
      )

      check_true(
        haskey(d, "anyonwiki_code"),
        "FusionRings.ring_to_dict(zn_fusion_ring(2)) did not contain key \"anyonwiki_id\"",
      )

      char_ids = ["a" "b"; "c" "d"]
      ring_with_chars = change_properties(r, :characters => char_ids)
      check_equal(
        FusionRings.chtojs(ring_with_chars),
        [["a", "b"], ["c", "d"]],
        "chtojs transposed character rows and simple-object columns",
      )

      return check_true(
        haskey(d, "frobenius_perron_dimension"),
        "FusionRings.ring_to_dict(zn_fusion_ring(2)) did not contain key \"frobenius_perron_dimension\"",
      )
    end

    maybe_testset("reference", "3. reference / Anyonica parity") do
      data = load_anyonica_data("zn_tables.json")

      for idx in oracle_case_indices("zn_tables.json", data)
        r = fusion_ring(json_int_3tensor(data["Output"][idx]); skip_check = true)

        check_equal(
          FusionRings.mttojs(r),
          data["Output"][idx],
          "FusionRings.mttojs did not reproduce Anyonica zn_tables.json output case $idx",
        )

        d = FusionRings.ring_to_dict(r)
        check_true(
          haskey(d, "mult_tab"),
          "FusionRings.ring_to_dict output did not include mult_tab for Anyonica zn_tables.json case $idx",
        )

        check_equal_tensor(
          FusionRings.mtfromjs(d),
          multiplication_table(r),
          "FusionRings.mtfromjs(FusionRings.ring_to_dict(r)) failed for Anyonica zn_tables.json case $idx",
        )
      end
    end
  end

  # ============================================================
  # End-to-end import/export
  # ============================================================

  @testset "end-to-end import/export" begin
    maybe_testset("basic", "1. basic construction") do
      mktempdir() do dir
        r = zn_fusion_ring(2)
        file = joinpath(dir, "ring.json")

        FusionRings.export_ring(file, r)
        check_true(isfile(file), "FusionRings.export_ring did not create the output file")

        r2 = FusionRings.import_ring(file)
        check_true(r2 isa FusionRing, "import_ring did not return a FusionRing")

        js_without_automorphisms = FusionRings.ring_to_dict(r)
        delete!(js_without_automorphisms, "automorphisms")
        r3 = FusionRings.import_ring(js_without_automorphisms)
        return check_true(
          ismissing(r3.automorphism_group),
          "import_ring failed to preserve missing automorphism metadata",
        )
      end
    end

    maybe_testset("intermediate", "2. intermediate correctness") do
      mktempdir() do dir
        r = zn_fusion_ring(2)
        file = joinpath(dir, "ring.json")

        FusionRings.export_ring(file, r)
        r2 = FusionRings.import_ring(file)

        check_equal_tensor(
          multiplication_table(r2),
          multiplication_table(r),
          "import_ring(export_ring(r)) did not preserve the multiplication table for r = zn_fusion_ring(2)",
        )

        check_equal(
          rank(r2),
          rank(r),
          "import_ring(export_ring(r)) did not preserve the rank for r = zn_fusion_ring(2)",
        )

        return check_equal(
          labels(r2),
          labels(r),
          "import_ring(export_ring(r)) did not preserve labels for r = zn_fusion_ring(2)",
        )
      end
    end

    maybe_testset("reference", "3. reference / Anyonica parity") do
      data = load_anyonica_data("tensor_product_tables.json")

      for idx in oracle_case_indices("tensor_product_tables.json", data; max_cases = 6)
        r = fusion_ring(json_int_3tensor(data["Output"][idx]); skip_check = true)

        mktempdir() do dir
          file = joinpath(dir, "anyonica_tensor_product_case_$idx.json")

          FusionRings.export_ring(file, r)
          r2 = FusionRings.import_ring(file)

          check_equal_tensor(
            multiplication_table(r2),
            multiplication_table(r),
            "import_ring(export_ring(r)) failed for Anyonica tensor_product_tables.json output case $idx",
          )
          return check_equal(
            rank(r2),
            rank(r),
            "import_ring(export_ring(r)) did not preserve rank for Anyonica tensor_product_tables.json output case $idx",
          )
        end
      end
    end
  end

  # ============================================================
  # Multi-ring export/import
  # ============================================================

  @testset "multi-ring export/import" begin
    maybe_testset("basic", "1. basic construction") do
      rs = [zn_fusion_ring(2), zn_fusion_ring(3)]
      d = FusionRings.rings_to_dict(rs)

      check_true(d isa Dict, "FusionRings.rings_to_dict did not return a Dict")
      check_true(haskey(d, "data"), "rings_to_dict output did not contain key \"data\"")

      mktempdir() do dir
        file = joinpath(dir, "rings.json")
        FusionRings.export_rings(file, rs)
        return check_true(
          isfile(file), "FusionRings.export_rings did not create the output file"
        )
      end
    end

    maybe_testset("intermediate", "2. intermediate correctness") do
      rs = [zn_fusion_ring(2), zn_fusion_ring(3)]
      d = FusionRings.rings_to_dict(rs)

      check_true(
        haskey(d, "info"), "FusionRings.rings_to_dict output did not contain key \"info\""
      )

      mktempdir() do dir
        file = joinpath(dir, "rings.json")
        FusionRings.export_rings(file, rs)

        loaded = FusionRings.import_rings(file)
        check_equal(
          length(loaded),
          length(rs),
          "FusionRings.import_rings(export_rings(rs)) did not preserve the number of rings",
        )

        for i in eachindex(rs)
          check_equal_tensor(
            multiplication_table(loaded[i]),
            multiplication_table(rs[i]),
            "FusionRings.import_rings(export_rings(rs)) did not preserve multiplication table for ring $i",
          )
        end
      end
    end

    maybe_testset("reference", "3. reference / Anyonica parity") do
      data = load_anyonica_data("is_group_ring.json")
      inds = oracle_case_indices("is_group_ring.json", data; max_cases = 5)

      rs = [ring_from_anyonica_code(data["Input"][idx]) for idx in inds]

      mktempdir() do dir
        file = joinpath(dir, "anyonica_rings.json")

        FusionRings.export_rings(file, rs)
        loaded = FusionRings.import_rings(file)

        check_equal(
          length(loaded),
          length(rs),
          "FusionRings.import_rings(export_rings(rs)) did not preserve number of Anyonica reference rings",
        )

        for i in eachindex(rs)
          check_equal_tensor(
            multiplication_table(loaded[i]),
            multiplication_table(rs[i]),
            "FusionRings.import_rings(export_rings(rs)) did not preserve Anyonica reference ring $i",
          )
        end
      end
    end
  end
end
