LamaWineryServer = LamaWineryServer or {}

-- Vše je nastavené na jednom místě: Config.Webhooks v config.lua
-- Kategorie: Placer, Production, Aging, Sales
function LamaWineryServer.SendWebhook(category, title, description, color)
    local cfg = Config.Webhooks
    if type(cfg) ~= 'table' or not cfg.Enabled then return end
    local url = cfg[category]
    if type(url) ~= 'string' then return end
    url = url:gsub('%s+', '')
    if url == '' or url:find('YOUR_WEBHOOK') then return end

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