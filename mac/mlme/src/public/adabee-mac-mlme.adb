--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.MAC.MLME.PIB;
with AdaBee.MAC.MLME.Metrics;
with AdaBee.MAC.MLME.RNG;
with AdaBee.MAC.MLME.Unslotted_CSMA_CA;

pragma Unreferenced (AdaBee.MAC.MLME.PIB);
pragma Unreferenced (AdaBee.MAC.MLME.Metrics);
pragma Unreferenced (AdaBee.MAC.MLME.Unslotted_CSMA_CA);

package body AdaBee.MAC.MLME
  with
    SPARK_Mode,
    Refined_State =>
      (PIB_Attributes_Data =>
         (AdaBee.MAC.MLME.PIB.DB, AdaBee.MAC.MLME.PIB.Sec_DB),
       MAC_Metrics         =>
         (AdaBee.MAC.MLME.Metrics.MAC_Retry_Count,
          AdaBee.MAC.MLME.Metrics.MAC_Multiple_Retry_Count,
          AdaBee.MAC.MLME.Metrics.MAC_Tx_Fail_Count,
          AdaBee.MAC.MLME.Metrics.MAC_Security_Failure,
          AdaBee.MAC.MLME.Metrics.MAC_Duplicate_Frame_Count,
          AdaBee.MAC.MLME.Metrics.MAC_Rx_Success_Count,
          AdaBee.MAC.MLME.Metrics.MAC_Nack_Count),
       MLME_RNG            => AdaBee.MAC.MLME.RNG.RNG_State,
       CSMA_CA_State       => AdaBee.MAC.MLME.Unslotted_CSMA_CA.CSMA_CA_State)
is

   --------------------
   -- Initialize_RNG --
   --------------------

   procedure Initialize_RNG is
   begin
      AdaBee.MAC.MLME.RNG.Initialize;
   end Initialize_RNG;

end AdaBee.MAC.MLME;
