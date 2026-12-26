with NRF52840;
with NRF52840.GPIO;

package body AdaBee.Performance_Tracing.Aux
  with SPARK_Mode => Off
is

   use NRF52840;
   use NRF52840.GPIO;

   ---------------------
   -- Begin_Radio_ISR --
   ---------------------

   procedure Begin_Radio_ISR is
   begin
      P1_Periph.OUTSET := (As_Array => False, Val => 2**12);
   end Begin_Radio_ISR;

   -------------------
   -- End_Radio_ISR --
   -------------------

   procedure End_Radio_ISR is
   begin
      P1_Periph.OUTCLR := (As_Array => False, Val => 2**12);
   end End_Radio_ISR;

   -------------------
   -- Begin_EGU_ISR --
   -------------------

   procedure Begin_EGU_ISR is
   begin
      P1_Periph.OUTSET := (As_Array => False, Val => 2**13);
   end Begin_EGU_ISR;

   -----------------
   -- End_EGU_ISR --
   -----------------

   procedure End_EGU_ISR is
   begin
      P1_Periph.OUTCLR := (As_Array => False, Val => 2**13);
   end End_EGU_ISR;

   -------------------
   -- Begin_RTC_ISR --
   -------------------

   procedure Begin_RTC_ISR is
   begin
      P1_Periph.OUTSET := (As_Array => False, Val => 2**14);
   end Begin_RTC_ISR;

   -----------------
   -- End_RTC_ISR --
   -----------------

   procedure End_RTC_ISR is
   begin
      P1_Periph.OUTCLR := (As_Array => False, Val => 2**14);
   end End_RTC_ISR;

   ---------------------
   -- Begin_TIMER_ISR --
   ---------------------

   procedure Begin_TIMER_ISR is
   begin
      P1_Periph.OUTSET := (As_Array => False, Val => 2**15);
   end Begin_TIMER_ISR;

   -------------------
   -- End_TIMER_ISR --
   -------------------

   procedure End_TIMER_ISR is
   begin
      P1_Periph.OUTCLR := (As_Array => False, Val => 2**15);
   end End_TIMER_ISR;

begin
   P1_Periph.PIN_CNF_12 :=
     (DIR    => Output,
      INPUT  => Disconnect,
      PULL   => Disabled,
      DRIVE  => S0S1,
      SENSE  => Disabled,
      others => <>);

   P1_Periph.PIN_CNF_13 :=
     (DIR    => Output,
      INPUT  => Disconnect,
      PULL   => Disabled,
      DRIVE  => S0S1,
      SENSE  => Disabled,
      others => <>);

   P1_Periph.PIN_CNF_14 :=
     (DIR    => Output,
      INPUT  => Disconnect,
      PULL   => Disabled,
      DRIVE  => S0S1,
      SENSE  => Disabled,
      others => <>);

   P1_Periph.PIN_CNF_15 :=
     (DIR    => Output,
      INPUT  => Disconnect,
      PULL   => Disabled,
      DRIVE  => S0S1,
      SENSE  => Disabled,
      others => <>);

   P1_Periph.OUTCLR :=
     (As_Array => True,
      Arr      => [12 .. 15 => Clear, others => OUTCLR_PIN0_Field_Reset]);
end AdaBee.Performance_Tracing.Aux;
