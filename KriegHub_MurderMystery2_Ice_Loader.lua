-- KRIEG HUB: versioned local cache for the separate Ice build.
local globals = type(getgenv)=="function" and getgenv() or _G
if globals.__kriegIceLoading then return end
globals.__kriegIceLoading = true
local function launch()
    local started = os.clock()
    local stats = {cache=false, download=0, compile=0, initialize=0}
    local root = "https://raw.githubusercontent.com/zuzinn888-star/KriegHub_MurderMystery2/"
    local json = game:GetService("HttpService")
    local manifestPath = "KriegHub/cache/ice_version.json"
    local function read(path)
        if type(readfile)~="function" or type(isfile)~="function" then return nil end
        local ok,value=pcall(function() if isfile(path) then return readfile(path) end end)
        return ok and type(value)=="string" and value or nil
    end
    local function write(path,value)
        if type(writefile)~="function" then return end
        pcall(function()
            if type(makefolder)=="function" then
                for _,folder in {"KriegHub","KriegHub/cache"} do
                    if type(isfolder)~="function" or not isfolder(folder) then pcall(makefolder,folder) end
                end
            end
            writefile(path,value)
        end)
    end
    local function decode(value)
        if type(value)~="string" then return nil end
        local ok,data=pcall(json.JSONDecode,json,value)
        if not ok or type(data)~="table" or type(data.revision)~="string"
            or not data.revision:match("^%x+$") or #data.revision~=24
            or type(data.size)~="number" or data.size<1 or data.size>20000000
            or type(data.url)~="string" then return nil end
        local suffix=data.url:sub(#root+1)
        if data.url:sub(1,#root)~=root or not suffix:match("^%x+/KriegHub_MurderMystery2_Ice%.lua$") then return nil end
        return data
    end
    local previousText=read(manifestPath)
    local previous=decode(previousText)
    local now=os.time()
    local age=previous and type(previous.checkedAt)=="number" and now-previous.checkedAt or math.huge
    local fresh=age>=0 and age<30 and globals.KriegIceForceUpdate~=true
    local manifest=fresh and previous or nil
    if not manifest then
        local fetched,text=pcall(function()
            return game:HttpGet(root.."main/KriegHub_MurderMystery2_Ice.version.json?v="..tostring(now))
        end)
        manifest=fetched and decode(text) or nil
        if manifest then manifest.checkedAt=now end
    end
    manifest=manifest or previous
    assert(manifest,"Krieg Hub: update check failed; no cached version is available")
    local function obtain(info)
        local path="KriegHub/cache/ice_"..info.revision..".lua"
        local footer="-- KRIEG_BUILD "..info.revision.."\n"
        local function valid(source)
            return type(source)=="string" and #source==info.size and source:sub(-#footer)==footer
        end
        local source=read(path)
        local cached=valid(source)
        if not cached then
            local at=os.clock()
            source=game:HttpGet(info.url)
            stats.download+=os.clock()-at
            assert(valid(source),"Krieg Hub: incomplete download; try again")
        end
        local at=os.clock()
        local compiled,message=loadstring(source,"KriegHub Ice package")
        stats.compile+=os.clock()-at
        if not compiled and cached then
            source=game:HttpGet(info.url)
            assert(valid(source),"Krieg Hub: incomplete download")
            compiled,message=loadstring(source,"KriegHub Ice package")
            cached=false
        end
        assert(compiled,message)
        if not cached then write(path,source) end
        stats.cache=cached
        return compiled
    end
    local ok,compiled=pcall(obtain,manifest)
    if not ok and previous and previous.revision~=manifest.revision then
        manifest=previous
        ok,compiled=pcall(obtain,manifest)
    end
    assert(ok,compiled)
    write(manifestPath,json:JSONEncode(manifest))
    local at=os.clock()
    local result=table.pack(compiled())
    stats.initialize=os.clock()-at
    stats.total=os.clock()-started
    stats.revision=manifest.revision
    globals.__kriegIceBoot=stats
    return table.unpack(result,1,result.n)
end
local result=table.pack(xpcall(launch,function(message)
    return debug and debug.traceback and debug.traceback(tostring(message),2) or tostring(message)
end))
globals.__kriegIceLoading=nil
if not result[1] then error(result[2],0) end
return table.unpack(result,2,result.n)
