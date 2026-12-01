library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package beat_sync_pkg is
  type judgment_t is (J_NONE, J_MISS, J_GOOD, J_GREAT, J_PERFECT);

  function judgment_code(value : judgment_t) return std_logic_vector;
end package;

package body beat_sync_pkg is
  function judgment_code(value : judgment_t) return std_logic_vector is
  begin
    case value is
      when J_NONE    => return "000";
      when J_MISS    => return "001";
      when J_GOOD    => return "010";
      when J_GREAT   => return "011";
      when J_PERFECT => return "100";
    end case;
  end function;
end package body;
