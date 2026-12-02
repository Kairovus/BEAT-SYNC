# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  ipgui::add_param $IPINST -name "H_ACTIVE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "H_SYNC_END" -parent ${Page_0}
  ipgui::add_param $IPINST -name "H_SYNC_START" -parent ${Page_0}
  ipgui::add_param $IPINST -name "H_TOTAL" -parent ${Page_0}
  ipgui::add_param $IPINST -name "V_ACTIVE" -parent ${Page_0}
  ipgui::add_param $IPINST -name "V_SYNC_END" -parent ${Page_0}
  ipgui::add_param $IPINST -name "V_SYNC_START" -parent ${Page_0}
  ipgui::add_param $IPINST -name "V_TOTAL" -parent ${Page_0}


}

proc update_PARAM_VALUE.H_ACTIVE { PARAM_VALUE.H_ACTIVE } {
	# Procedure called to update H_ACTIVE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.H_ACTIVE { PARAM_VALUE.H_ACTIVE } {
	# Procedure called to validate H_ACTIVE
	return true
}

proc update_PARAM_VALUE.H_SYNC_END { PARAM_VALUE.H_SYNC_END } {
	# Procedure called to update H_SYNC_END when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.H_SYNC_END { PARAM_VALUE.H_SYNC_END } {
	# Procedure called to validate H_SYNC_END
	return true
}

proc update_PARAM_VALUE.H_SYNC_START { PARAM_VALUE.H_SYNC_START } {
	# Procedure called to update H_SYNC_START when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.H_SYNC_START { PARAM_VALUE.H_SYNC_START } {
	# Procedure called to validate H_SYNC_START
	return true
}

proc update_PARAM_VALUE.H_TOTAL { PARAM_VALUE.H_TOTAL } {
	# Procedure called to update H_TOTAL when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.H_TOTAL { PARAM_VALUE.H_TOTAL } {
	# Procedure called to validate H_TOTAL
	return true
}

proc update_PARAM_VALUE.V_ACTIVE { PARAM_VALUE.V_ACTIVE } {
	# Procedure called to update V_ACTIVE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.V_ACTIVE { PARAM_VALUE.V_ACTIVE } {
	# Procedure called to validate V_ACTIVE
	return true
}

proc update_PARAM_VALUE.V_SYNC_END { PARAM_VALUE.V_SYNC_END } {
	# Procedure called to update V_SYNC_END when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.V_SYNC_END { PARAM_VALUE.V_SYNC_END } {
	# Procedure called to validate V_SYNC_END
	return true
}

proc update_PARAM_VALUE.V_SYNC_START { PARAM_VALUE.V_SYNC_START } {
	# Procedure called to update V_SYNC_START when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.V_SYNC_START { PARAM_VALUE.V_SYNC_START } {
	# Procedure called to validate V_SYNC_START
	return true
}

proc update_PARAM_VALUE.V_TOTAL { PARAM_VALUE.V_TOTAL } {
	# Procedure called to update V_TOTAL when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.V_TOTAL { PARAM_VALUE.V_TOTAL } {
	# Procedure called to validate V_TOTAL
	return true
}


proc update_MODELPARAM_VALUE.H_ACTIVE { MODELPARAM_VALUE.H_ACTIVE PARAM_VALUE.H_ACTIVE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.H_ACTIVE}] ${MODELPARAM_VALUE.H_ACTIVE}
}

proc update_MODELPARAM_VALUE.H_TOTAL { MODELPARAM_VALUE.H_TOTAL PARAM_VALUE.H_TOTAL } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.H_TOTAL}] ${MODELPARAM_VALUE.H_TOTAL}
}

proc update_MODELPARAM_VALUE.H_SYNC_START { MODELPARAM_VALUE.H_SYNC_START PARAM_VALUE.H_SYNC_START } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.H_SYNC_START}] ${MODELPARAM_VALUE.H_SYNC_START}
}

proc update_MODELPARAM_VALUE.H_SYNC_END { MODELPARAM_VALUE.H_SYNC_END PARAM_VALUE.H_SYNC_END } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.H_SYNC_END}] ${MODELPARAM_VALUE.H_SYNC_END}
}

proc update_MODELPARAM_VALUE.V_ACTIVE { MODELPARAM_VALUE.V_ACTIVE PARAM_VALUE.V_ACTIVE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.V_ACTIVE}] ${MODELPARAM_VALUE.V_ACTIVE}
}

proc update_MODELPARAM_VALUE.V_TOTAL { MODELPARAM_VALUE.V_TOTAL PARAM_VALUE.V_TOTAL } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.V_TOTAL}] ${MODELPARAM_VALUE.V_TOTAL}
}

proc update_MODELPARAM_VALUE.V_SYNC_START { MODELPARAM_VALUE.V_SYNC_START PARAM_VALUE.V_SYNC_START } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.V_SYNC_START}] ${MODELPARAM_VALUE.V_SYNC_START}
}

proc update_MODELPARAM_VALUE.V_SYNC_END { MODELPARAM_VALUE.V_SYNC_END PARAM_VALUE.V_SYNC_END } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.V_SYNC_END}] ${MODELPARAM_VALUE.V_SYNC_END}
}

