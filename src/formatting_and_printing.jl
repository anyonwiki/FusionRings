# ┌────────────────────────────────────────────────────────────────────────────┐
# │                              Pretty printing                               │
# └────────────────────────────────────────────────────────────────────────────┘

function transform_integer(i::Int, dict::Dict)
  dgts = digits(i; base = 10)
  return join(reverse([dict[j] for j in dgts]))
end

bold_integer(i::Int)::String = transform_integer(i, bold_digits_dict)

bold_digits_dict = Dict(
  0 => "𝟎",
  1 => "𝟏",
  2 => "𝟐",
  3 => "𝟑",
  4 => "𝟒",
  5 => "𝟓",
  6 => "𝟔",
  7 => "𝟕",
  8 => "𝟖",
  9 => "𝟗",
)

subscript_integer(i::Int)::String = transform_integer(i, subs_digits_dict)

subs_digits_dict = Dict(
  0 => "₀",
  1 => "₁",
  2 => "₂",
  3 => "₃",
  4 => "₄",
  5 => "₅",
  6 => "₆",
  7 => "₇",
  8 => "₈",
  9 => "₉",
)

function superscript_integer(i::Int)
  return transform_integer(i, sup_digits_dict)
end

sup_digits_dict = Dict(
  0 => "⁰",
  1 => "¹",
  2 => "²",
  3 => "³",
  4 => "⁴",
  5 => "⁵",
  6 => "⁶",
  7 => "⁷",
  8 => "⁸",
  9 => "⁹",
)

# Formatting of fusion rings
# Names are grouped per category. The user can change the order of importance preference of which
# category is used to display the names of all rings

global _naming_priority_order = [
  "quantum_group_like", "group_like", "physics", "miscellaneous"
]
global _naming_allow_exceptions = true
global _naming_exceptions = Dict([2, 1, 0, 2] => "Fibonacci", [3, 1, 0, 1] => "Ising")

export set_naming_priority!

function set_naming_priority!(v::Vector{String})
  v ⊈ _naming_priority_order && error(
    "The priorities given for naming should be a subset of [ \"quantum_group_like\", \"group_like\", \"physics\", \"miscellaneous\" ] ",
  )
  np = copy(v)
  for s in _naming_priority_order
    s ∉ np && push!(np, s)
  end
  return global _naming_priority_order = np
end

export set_naming_exceptions!

function set_naming_exceptions!(b::Bool)
  return global _naming_allow_exceptions = b
end

function set_naming_exceptions(d::Dict{Vector{Int64}, String})
  !all(c -> length(c) == 4, collect(keys(d))) && error(
    "The keys of the dictionary of naming exceptions should be anyonwiki_codes, i.e. integer vectors of lenght 4.",
  )

  return global _naming_exceptions = d
end

function name(fr::FusionRing)
  c = anyonwiki_code(fr)
  _naming_allow_exceptions && haskey( _naming_exceptions, c ) && return _naming_exceptions[c]

  nms = names(fr)

  for k in _naming_priority_order
    l = nms[k]
    !ismissing(l) && !isempty(l) && return first(l)
  end

  return missing
end

function Base.show(io::IO, ring::FusionRing)
  p(str) = print(io, str);
  n = name(ring)

  !ismissing(n) && return p("FR(" * n * ")")

  if !ismissing(ring.anyonwiki_code)
    return p("FR(" * join(string.(ring.anyonwiki_code), ", ") * ")")
  end

  props = string.(comap([rank, multiplicity, nnsd], ring))

  return p("FR(" * join(props, ", ") * ", ? )")
end

export print_multiplication_table

# TO DO: 
# * no nlonger use names - should be labels
# * labels should be printed as bold integers
# """
# Pretty prints the multiplication table as strings (no mutation).
# """
# function print_multiplication_table(fr::FusionRing; include_zeros::Bool=false)
#     N = multiplication_table(fr)
#     names = labels(fr)
#     r = length(names)
#     head = "× │ " * join(names, " │ ")
#     sep  = "──┼" * "───┼"^(r-1) * "──"
#     println(head); println(sep)
#     for i in 1:r
#         rowcells = String[]
#         for j in 1:r
#             d = fusion_product(fr, i, j)
#             if include_zeros
#                 parts = String[]
#                 for c in 1:r
#                     m = get(d,c,0)
#                     if m==0; push!(parts, "0 "*names[c])
#                     elseif m==1; push!(parts, names[c])
#                     else; push!(parts, string(m," ",names[c]))
#                     end
#                 end
#                 push!(rowcells, join(parts, " + "))
#             else
#                 isempty(d) && push!(rowcells, "0") && continue
#                 push!(rowcells,
#                     join([ m==1 ? names[c] : string(m," ",names[c]) for (c,m) in d ], " + "))
#             end
#         end
#         println(names[i], " │ ", join(rowcells, " │ "))
#     end
#     nothing
# end

function print_multiplication_table(r::FusionRing)
  rk = rank(r)
  mt = multiplication_table(r)

  tab = fill("", rk, rk)
  for i in 1:rk, j in 1:rk
    tab[i, j] = row_to_string(r, mt[i, j, :])
  end
  return tab
end

export pmt

pmt = print_multiplication_table

export row_to_string

function row_to_string(r::FusionRing, row)::String
  n            = length(row)
  el_names     = labels(r)
  non_zero_ind = findall(i -> row[i] > 0, 1:n)
  to_string(i) = element_to_string(row[i], el_names[i])

  return join(map(to_string, non_zero_ind), " ⊕ ")
end

function element_to_string(mult, elem)::String
  if mult == 0
    return ""
  elseif mult == 1
    return elem
  else
    return string(mult) * " " * elem
  end
end

"Pretty one-liner: `a × b = ...` using printed names; `a,b` are indices."
function product_string(fr::FusionRing, a::Int, b::Int)
  names = labels(fr)
  d = fusion_product(fr, a, b)
  rhs = if isempty(d)
    "0"
  else
    function tostr(tuple)
      c, m = tuple
      return m == 1 ? names[c] : string(m, " ", names[c])
    end

    outcomes = sort(collect(d); by = (x->x[1]))
    join(tostr.(outcomes), " ⊕ ")
  end
  return string(names[a], " × ", names[b], " = ", rhs)
end

function export_tex_reps(filename::String, v::Vector{QQBarFieldElem}; try_cyclo = false)
  data = Dict(qqb_id(x) => tex_reps(x) for x in v)

  open(filename, "w") do f
    return JSON.json(f, data; pretty = true, inline_limit = 10)
  end
end

function tex_reps(x::QQBarFieldElem, qqbid::String; try_cyclo = false)::Dict{String,String}
  rat = rational_tex_rep(x)
  if rat != ""
    return Dict(
      "radical"   => rat,
      "cyclo"     => rat,
      "general"   => qqb_id_rep(qqbid),
    )
  end

  ps = power_sum_tex_rep(x)
  if ps != ""
    cyc = ps
  elseif (ps == "") && try_cyclo
    cyc = cyclo_tex_rep(x)
  else
    cyc = ""
  end

  return Dict(
    "radical"   => radicals_tex_rep(x),
    "cyclo"     => cyc,
    "general"   => qqb_id_rep(qqbid),
  )
end

function tex_reps(x::QQBarFieldElem; try_cyclo = false )
  tex_reps(x, qqb_id(x) ,try_cyclo = try_cyclo, )
end

function qqb_id_rep(s::String)::String
  R, x = QQ["x"]
  nums = split(s,"_")
  coeffs = parse.(BigInt, nums[1:end-2])
  n = nums[end]

  return fix_poly_string("[" * string(R(coeffs)) * "]_{" * n * "}")
end

qqb_id_rep(x::QQBarFieldElem)::String = qqb_id_rep(qqb_id(x))

function fix_fractions(str::String)::String
  return replace(str, r"(?<p>\d+)//(?<q>\d+)" => s"\\frac{\g<p>}{\g<q>}")
end

function fix_mult(str::String)::String
  return replace(str, "*" => "")
end

function fix_spaces(str::String)::String
  return replace(str, " " => "")
end

function fix_powers(str::String)::String
  return replace(str, r"\^(?<p>\d{2,})" => s"^{\g<p>}")
end

function fix_cyclo(str::String)::String
  return replace(str, r"zeta\((?<deg>\d+)\)" => s"\\zeta_{\g<deg>}")
end

function fix_poly_string(str::String)::String
  return (fix_fractions ∘ fix_mult ∘ fix_spaces ∘ fix_powers)(str)
end

function cyclo_tex_rep(x::QQBarFieldElem)
  a, emb = to_composite_field(x)

  !is_abelian(parent(a)) && return ""

  cyclo_el, emb2, deg = to_cyclotomic_field(a, emb)
  # the generator of the cyclotomic field might not be the canonical
  # one, i.e. ζ_n might not be e^{2πi/n} so we need to find out
  # for which j, ζ_n = e^{2πi*j/n}
  L    = parent(cyclo_el)
  cgen = gen(L)
  for j in 1:deg
    if QQBar( ζ(deg)^j ) == emb2(cgen)
      ϕ = hom(L,QQab,ζ(deg)^j)
      return (fix_cyclo ∘ fix_poly_string ∘ string ∘ ϕ)(cyclo_el)
    end
  end
  error("Couldn't find embedding from cyclotomics into algebraic_closure(QQ)")
end

function radicals_tex_rep(x::QQBarFieldElem)
  mp = minpoly(x)
  d  = degree(mp)
  if d == 1
    mp, q = collect(coefficients(mp))
    fix_poly_string(string(-mp//q))
  elseif d == 2
    # output string consists of 4 parts:
    # <-b/2a> * <sign> * <factor/a2> * <sqrt{Δ/factor^2}>
    #   s1    *   s2   *     s3      *        s4
    QQb     = algebraic_closure(QQ)
    c, b, a = collect(coefficients(mp))
    s1      = b == 0 ? "" : string(-b//(2*a))

    Δ    = b^2 - 4*a*c
    pval = (-QQb(b) + sqrt(QQb(Δ)))//(2*a)
    s2   =
      if pval != x
        "-"
      else
        s1 == "" ? "" : "+"
      end

    (d, e) = factor_squares(Δ)
    s3     = d//(2*a) == 1 ? "" : string(d//(2*a))

    s4 =
      if e == 1
        ""
      elseif e == -1
        "i"
      elseif e > 0
        string("\\sqrt{", e , "}")
      else
        string("\\sqrt{", -e , "} i")
      end

    return fix_poly_string(string(s1, s2, s3, s4))
  else
    ""
  end
end

# writes an integer as a multiplication of a squared integer
# and a non-square
function factor_squares(x)
  zzx = ZZ(x)
  sq_factors = filter(λ -> λ[2] > 1, (collect ∘ factor)(zzx))
  length(sq_factors) == 0 && return (1, x)

  sq  = prod(a^ZZ(floor(ZZ(b)//2)) for (a, b) in sq_factors)
  nsq = zzx/sq^2

  return (sq, nsq)
end

#TODO: surely there must be a better way...
function rational_tex_rep(x::QQBarFieldElem)
  if isinteger(x)
    m = - first(collect(coefficients(minpoly(x))))
    return string(m)
  elseif is_rational(x)
    cf = collect(coefficients(minpoly(x)))
    return fix_poly_string(string(-cf[1]//cf[2]))
  else
    return ""
  end
end

# represent root of pol of form 1 + ax + (ax)^2 +... +(ax)^n
function power_sum_tex_rep(x::QQBarFieldElem)
  mp = minimal_polynomial(x)
  if is_power_sum(mp)
    a = (collect(coefficients(mp)))[2]
    n = degree(mp)
    i = findfirst(j -> QQb(ζ(n+1)^j) == a*x, 0:n) - 1 #-1 since first el is 0
    factorstring =
      if a == 1
        ""
      elseif a == -1
        "-"
      else
        string(1//a)
      end
    return string(factorstring, "\\zeta_{", n+1, "}^{", i, "}")
  else
    return ""
  end
end

function is_power_sum(poly::QQPolyRingElem)
  return (is_geometric_array ∘ collect ∘ coefficients)(poly)
end

function is_geometric_array(a::Vector{T}) where {T}
  length(a) == 0 && return true
  length(a) == 1 && return (a[1] == 1)

  a[1] ≠ 1 && return false

  gen = a[2]
  for i in 2:(length(a) - 1)
    gen^i != a[i + 1] && return false
  end

  return true
end
