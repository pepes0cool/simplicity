package util

import db "github.com/pepes0cool/simplicity/db/sqlc"

func IsValidActiveType(active db.ActiveType) bool {
	switch active {
	case db.ActiveTypeVERYACTIVE,
		db.ActiveTypeMODERATELYACTIVE,
		db.ActiveTypeLIGHTLYACTIVE,
		db.ActiveTypeNOTVERYACTIVE:
		return true
	default:
		return false
	}
}

func IsValidGoal(goals []db.UserGoal) bool {
	for _, goal := range goals {
		switch goal {
		case db.UserGoalWEIGHTLOSS,
			db.UserGoalMUSCLEGAIN,
			db.UserGoalIMPROVEENDURANCE,
			db.UserGoalINCREASESTRENGTH,
			db.UserGoalFLEXIBILITY,
			db.UserGoalSTRESSRELIEF,
			db.UserGoalGENERALFITNESS,
			db.UserGoalSPORTSPERFORMANCE,
			db.UserGoalHEALTHMANAGEMENT,
			db.UserGoalBALANCEANDSTABILITY:
			return true
		default:
			return false
		}
	}
	return false
}
