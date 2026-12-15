LamaWineryServer = LamaWineryServer or {}

function LamaWineryServer.SendWebhook(category, title, description, color)
    if not Config.Webhooks or not Config.Webhooks.Enabled then return end
    local url = Config.Webhooks[category]
    if not url or url == '' or url:find('YOUR_WEBHOOK') then return end

    local embed = {
        {
            title = title,
            description = description,
            color = color or 8388736,
            footer = {
                text = ('lama_winery • %s'):format(os.date('%d.%m.%Y %H:%M:%S'))
            }
        }
    }

    PerformHttpRequest(url, function() end, 'POST', json.encode({
        username = 'Vinařství Log',
        embeds = embed
    }), { ['Content-Type'] = 'application/json' })
end