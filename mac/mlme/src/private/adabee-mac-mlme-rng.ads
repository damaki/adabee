--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

--  Random Number Generator for the MAC Layer Management Entity (MLME).
--
--  This RNG provides random numbers for non-cryptographic purposes, such as
--  random CSMA-CA backoffs.

with AdaBee.Hardware_Entropy;

private package AdaBee.MAC.MLME.RNG
  with
    Elaborate_Body,
    SPARK_Mode,
    Always_Terminates,
    Abstract_State => (RNG_State with Part_Of => MLME_RNG)
is

   procedure Initialize
   with
     Global =>
       (In_Out => AdaBee.Hardware_Entropy.Entropy_Source, Output => RNG_State);

   procedure Get_Random_U32 (Value : out Interfaces.Unsigned_32)
   with Inline, Global => (In_Out => RNG_State);

end AdaBee.MAC.MLME.RNG;
