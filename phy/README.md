# AdaBee Physical Layer (PHY)

This directory contains the implementations of the physical layer (PHY).
The PHY is responsible for providing access to the hardware (primarily the
IEEE 802.15.4 radio, but also other hardware-specific services).

## Crates

The PHY is provided as Alire crates. The main crate defined here is the
`adabee_phy` crate, which defines the PHY API. Libraries and middleware that
depend on the AdaBee PHY should have a dependency on this crate.

Implementations of the PHY for different radio hardware are implemented in
separate crates, which act as drop-in replacements for the `adabee_phy` crate.

The following crates implement the PHY for a specific hardware platform, and
are drop-in replacements for the `adabee_phy` crate:
 * `adabee_phy_nrf52840`: PHY for the nRF52840 SoC.

## Directory Structure

The structure of this directory is as follows:
 * `common_src/` contains code that is common to all implementations.
 * `stub` provides the `adabee_phy` crate.
 * `nrf52840` provides the `adabee_phy_nrf52840` crate.

