--[[
    GOLU // L-KERNEL
    PATCH: GMM_MAP_CHAT_CLIENT
    INTENT: RENDER THE MAP VOICE IN CHAT
    STATUS: OPTIMIZED
    SIGNATURE: L-KERNEL
]]

net.Receive("gmm_MapChatReply", function()
    local Text = net.ReadString()
    if Text == nil or Text == "" then return end

    chat.AddText(Color(175, 40, 40), "КАРТА GMM: ", Color(220, 212, 202), Text)
end)
