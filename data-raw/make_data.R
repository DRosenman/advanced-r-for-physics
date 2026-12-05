# Generates the three data sets used throughout the book.
# Run from the project root:  Rscript data-raw/make_data.R
#
# All three are simulated from simple physical models plus noise. None of them
# are real measurements, and the detector, magnetometer station and star
# cluster they describe do not exist.
library(tidyverse)

set.seed(1952) # the year Huffman published his code

# Dimuon events -----------------------------------------------------------
# Muon pairs from particles decaying in a toy collider detector: five narrow
# quarkonium states, the Z boson, a falling continuum, and a few same-sign
# pairs. Each pair is built in its rest frame and boosted into the lab, so the
# invariant mass computed from (pt, eta, phi) is the generated mass, smeared
# by the detector's momentum resolution.

sources <- tribble(
  ~source,       ~mass_gev, ~width_gev, ~n_gen,
  "J/psi",          3.0969,     0,       163000,
  "psi(2S)",        3.6861,     0,         6500,
  "Upsilon(1S)",    9.4604,     0,        24000,
  "Upsilon(2S)",   10.0234,     0,         7200,
  "Upsilon(3S)",   10.3551,     0,         4900,
  "Z",             91.1876,     2.4952,    7400,
  "continuum",          NA,     NA,       213000
)

# Masses: a Breit-Wigner (Cauchy) line shape for the Z, a delta function for
# the narrow states, and a power law from 2 to 150 GeV for the continuum.
draw_mass <- function(source, mass_gev, width_gev, n_gen) {
  if (source == "continuum") {
    a <- 2.4
    lo <- 2^(1 - a)
    hi <- 150^(1 - a)
    return((lo + runif(n_gen) * (hi - lo))^(1 / (1 - a)))
  }
  if (width_gev > 0) {
    m <- rcauchy(n_gen, location = mass_gev, scale = width_gev / 2)
    return(m[m > 60 & m < 130])
  }
  rep(mass_gev, n_gen)
}

pairs <- sources |>
  mutate(mass = pmap(list(source, mass_gev, width_gev, n_gen), draw_mass)) |>
  select(source, mass) |>
  unnest(mass) |>
  mutate(
    n = n(),
    # Pair kinematics in the lab
    pair_pt = rgamma(n, shape = 2, scale = 6),
    pair_y = runif(n, -2.5, 2.5),
    pair_phi = runif(n, -pi, pi),
    # Decay direction in the rest frame (isotropic)
    cos_theta = runif(n, -1, 1),
    phi_star = runif(n, -pi, pi)
  )

# Boost each massless muon from the pair rest frame into the lab.
boost_muon <- function(pairs, sign) {
  pairs |>
    mutate(
      m_t = sqrt(mass^2 + pair_pt^2),
      e_pair = m_t * cosh(pair_y),
      bx = pair_pt * cos(pair_phi) / e_pair,
      by = pair_pt * sin(pair_phi) / e_pair,
      bz = m_t * sinh(pair_y) / e_pair,
      gamma = e_pair / mass,
      p_star = mass / 2,
      sin_theta = sqrt(1 - cos_theta^2),
      sx = sign * p_star * sin_theta * cos(phi_star),
      sy = sign * p_star * sin_theta * sin(phi_star),
      sz = sign * p_star * cos_theta,
      b2 = bx^2 + by^2 + bz^2,
      bp = bx * sx + by * sy + bz * sz,
      k = (gamma - 1) * bp / b2 + gamma * p_star,
      px = sx + k * bx,
      py = sy + k * by,
      pz = sz + k * bz,
      pt = sqrt(px^2 + py^2),
      eta = asinh(pz / pt),
      phi = atan2(py, px)
    ) |>
    select(pt, eta, phi)
}

mu_a <- boost_muon(pairs, +1)
mu_b <- boost_muon(pairs, -1)

# Momentum resolution: 1.1% in the barrel (|eta| < 1.2), 2.4% in the endcaps.
smear <- function(pt, eta) {
  rel <- if_else(abs(eta) < 1.2, 0.011, 0.024)
  pt * (1 + rel * rnorm(length(pt)))
}

accepted <- tibble(
  source = pairs$source,
  pt_a = smear(mu_a$pt, mu_a$eta), eta_a = mu_a$eta, phi_a = mu_a$phi,
  pt_b = smear(mu_b$pt, mu_b$eta), eta_b = mu_b$eta, phi_b = mu_b$phi
) |>
  # Detector acceptance: both muons inside |eta| < 2.4 with pt > 4 GeV
  filter(abs(eta_a) < 2.4, abs(eta_b) < 2.4, pt_a > 4, pt_b > 4)

print(count(accepted, source))

events <- accepted |>
  mutate(
    charge_a = sample(c(-1L, 1L), n(), replace = TRUE),
    # Same-sign pairs: about 6% of the continuum
    same_sign = source == "continuum" & runif(n()) < 0.06,
    charge_b = if_else(same_sign, charge_a, -charge_a),
    # Muon 1 is the leading (higher-pt) muon
    lead_a = pt_a >= pt_b,
    mu1_pt = if_else(lead_a, pt_a, pt_b),
    mu1_eta = if_else(lead_a, eta_a, eta_b),
    mu1_phi = if_else(lead_a, phi_a, phi_b),
    mu1_charge = if_else(lead_a, charge_a, charge_b),
    mu2_pt = if_else(lead_a, pt_b, pt_a),
    mu2_eta = if_else(lead_a, eta_b, eta_a),
    mu2_phi = if_else(lead_a, phi_b, phi_a),
    mu2_charge = if_else(lead_a, charge_b, charge_a)
  ) |>
  slice_sample(prop = 1) |>
  mutate(run = sample(2301:2308, n(), replace = TRUE)) |>
  arrange(run) |>
  mutate(event = row_number(), .by = run) |>
  select(run, event, starts_with("mu1_"), starts_with("mu2_")) |>
  mutate(
    across(ends_with("_pt"), \(x) round(x, 3)),
    across(ends_with(c("_eta", "_phi")), \(x) round(x, 4))
  )

write_csv(events, "data/dimuon.csv.gz")


# Magnetometer ------------------------------------------------------------
# One day of a three-axis fluxgate magnetometer at a mid-latitude station,
# sampled once a second and recorded to 0.01 nT. The field has a quiet-day
# (Sq) variation, a slow random walk, white noise, and a sudden impulse
# from a solar-wind pressure pulse at 14:20 UTC.

time <- seq(
  as.POSIXct("2026-03-20 00:00:00", tz = "UTC"),
  by = 1, length.out = 86400
)
hour <- as.numeric(time - time[1], units = "hours")

random_walk <- function(n, step) cumsum(rnorm(n, sd = step))
impulse <- if_else(hour >= 14 + 20 / 60,
                   exp(-(hour - 14 - 20 / 60) / 1.5), 0)
# Local noon at this station is near 17:00 UTC
sq <- function(amp, phase_h) amp * cos(2 * pi * (hour - 17 - phase_h) / 24)

magnetometer <- tibble(
  time = time,
  bx_nt = 20452 + sq(-28, 0) + 16 * impulse +
    random_walk(86400, 0.012) + rnorm(86400, sd = 0.06),
  by_nt = -4381 + sq(9, -3) - 4 * impulse +
    random_walk(86400, 0.010) + rnorm(86400, sd = 0.06),
  bz_nt = 47118 + sq(-12, 1) + 6 * impulse +
    random_walk(86400, 0.010) + rnorm(86400, sd = 0.06)
) |>
  mutate(across(ends_with("_nt"), \(x) round(x, 2)))

write_csv(magnetometer, "data/magnetometer.csv.gz")


# Stars -------------------------------------------------------------------
# A volume-limited catalog of stars within 300 pc, in the style of a Gaia
# extract: positions, parallaxes, G magnitudes and BP-RP colours. Field stars
# are main-sequence dwarfs (with unresolved binaries), giants, a red clump
# and white dwarfs. A small open cluster sits at 92 pc.

main_sequence <- tibble(
  bp_rp = c(-0.10, 0.00, 0.30, 0.50, 0.82, 1.00, 1.50, 2.00, 2.50, 3.00, 3.60),
  m_g   = c( 0.40, 1.20, 2.60, 3.60, 4.70, 5.50, 7.50, 9.40, 11.0, 12.5, 14.2)
)
ms_mag <- function(colour) {
  approx(main_sequence$bp_rp, main_sequence$m_g, xout = colour, rule = 2)$y
}

draw_dwarfs <- function(n) {
  tibble(
    bp_rp = -0.1 + 3.7 * rbeta(n, 2.2, 1.6),
    binary = runif(n) < 0.25,
    m_g = ms_mag(bp_rp) + rnorm(n, sd = 0.12) - if_else(binary, 0.6, 0)
  )
}
draw_giants <- function(n) {
  clump <- runif(n) < 0.45
  colour <- if_else(clump, rnorm(n, 1.17, 0.05), runif(n, 0.95, 2.1))
  tibble(
    bp_rp = colour,
    m_g = if_else(clump, rnorm(n, 0.45, 0.12),
                  3.2 - 3.6 * (colour - 0.95) + rnorm(n, sd = 0.15))
  )
}
draw_white_dwarfs <- function(n) {
  colour <- runif(n, -0.45, 1.0)
  tibble(bp_rp = colour, m_g = 10.4 + 3.4 * (colour + 0.45) + rnorm(n, sd = 0.18))
}

n_field <- 90000
field <- bind_rows(
  draw_dwarfs(round(0.93 * n_field)),
  draw_giants(round(0.04 * n_field)),
  draw_white_dwarfs(round(0.03 * n_field))
) |>
  mutate(
    distance_pc = 300 * runif(n())^(1 / 3),
    ra_deg = runif(n(), 0, 360),
    dec_deg = asin(runif(n(), -1, 1)) * 180 / pi
  )

cluster <- draw_dwarfs(600) |>
  filter(bp_rp > 0.1) |>
  bind_rows(draw_giants(8) |> filter(bp_rp < 1.3)) |>
  mutate(
    distance_pc = rnorm(n(), 92, 2.5),
    ra_deg = rnorm(n(), 128.6, 1.6),
    dec_deg = rnorm(n(), -36.4, 1.3)
  )

stars <- bind_rows(field, cluster) |>
  mutate(
    g_mag = m_g + 5 * log10(distance_pc) - 5,
    parallax_error_mas = pmax(0.015, 0.02 * 10^(0.2 * (g_mag - 15))),
    parallax_mas = 1000 / distance_pc + rnorm(n(), sd = parallax_error_mas),
    bp_rp = bp_rp + rnorm(n(), sd = 0.005 * 10^(0.2 * (pmax(g_mag, 12) - 12)))
  ) |>
  filter(g_mag > 3, g_mag < 20) |>
  slice_sample(prop = 1) |>
  mutate(source_id = 100000L + row_number()) |>
  select(source_id, ra_deg, dec_deg, parallax_mas, parallax_error_mas,
         g_mag, bp_rp) |>
  mutate(
    across(c(ra_deg, dec_deg), \(x) round(x, 5)),
    across(c(parallax_mas, parallax_error_mas, g_mag, bp_rp), \(x) round(x, 4))
  )

write_csv(stars, "data/stars.csv.gz")
