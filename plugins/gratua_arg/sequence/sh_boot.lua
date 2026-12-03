local ENDING_WAV_FRAMES = 6072412
local ENDING_WAV_RATE_HZ = 44100

ix.arg.bootLines = {
	"argEstablishingLinkWithTheCore",
	"argLoadingDataError",
	"argReconnectingOk",
	"argLoadingDataOk",
	"argCoreIsWithinAccessRange",
	"argSearchingForHandProtocolIn",
	"argBootProgress23",
	"argBootProgress47",
	"argBootProgress86",
	"argBootProgress88",
	"argBootProgress100",
	"argHandProtocolFoundSuccess",
	"argLoadingHandProtocolOk",
	"argCoreSetToAcceptCommands",
	"argReminderTheCoreIsA",
	"argAllYourSubsequentCommandsWill",
	"argPreparingTestLaunchOk",
	"argConnectingToVoiceAssistantOk",
	"argStartingTestOk",
	"argBootWait"
}

ix.arg.MAX_ANSWER_BYTES = 128
ix.arg.LOG_LIMIT = 9
ix.arg.BOOT_LEAD = 2
ix.arg.BOOT_INTERVAL = 0.85
ix.arg.BOOT_TAIL = 2

ix.arg.ENDING_MUSIC_AT = 2
ix.arg.ENDING_QUESTION_AT = 3
ix.arg.ENDING_RESPONSE_AT = 27
ix.arg.ENDING_CLEAR_AT = 35.5
ix.arg.ENDING_SUCCESS_AT = 43
ix.arg.ENDING_DURATION = ix.arg.ENDING_MUSIC_AT + ENDING_WAV_FRAMES / ENDING_WAV_RATE_HZ
ix.arg.EXIT_DURATION = 2
