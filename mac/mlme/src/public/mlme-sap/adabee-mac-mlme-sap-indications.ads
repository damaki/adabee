--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
pragma SPARK_Mode (On);

with System;

with LibSAP.Synchronous_User_Service_Access_Point;

with AdaBee.MAC.MLME.Task_Control;
with Adabee_Mlme_Config;

package AdaBee.MAC.MLME.SAP.Indications is new
  LibSAP.Synchronous_User_Service_Access_Point
    (Indication_Kind_Type        => MLME_Indication_Kind,
     Indication_Type             => MLME_Indication_Type,
     Response_Type               => MLME_Response_Type,
     Queue_Capacity              =>
       Adabee_Mlme_Config.MLME_Indication_Queue_Capacity,
     Indication_Kind             => Indication_Kind,
     Requires_Response           => Requires_Response,
     Indication_Requires_Cleanup => Indication_Requires_Cleanup,
     Response_Requires_Cleanup   => Response_Requires_Cleanup,
     Might_Require_Cleanup       => Indication_Kind_Requires_Cleanup,
     Valid_Indication            => Valid_Indication,
     Valid_Response              => Valid_Response,
     Notify_Indication_Pending   =>
       AdaBee.MAC.MLME.Task_Control.MAC_Events.Notify,
     Notify_Response_Pending     => Notify_Response_Pending,
     Priority                    => System.Priority'Last);
