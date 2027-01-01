local I,C=Inventory,Config
local cache,locks,touched={},{},{}
local dirty={}
I.cache,I.spec,I.players,I.views=cache,{},{},{}
I.core=exports['ewe-core']
local prefix,serial,ready=nil,0,false
function I.uid()
    serial=serial+1
    return prefix..'-'..serial
end
local upsert='INSERT INTO ewe_inventories(inventory_id,contents) VALUES(?,?) ON DUPLICATE KEY UPDATE contents=VALUES(contents)'
local function encode(r)
    local s=json.encode(r)
    I.check(s and #s<2000000,'FULL')
    return s
end
local function write(r)
    return {query=upsert,values={r.id,encode(r)}}
end
local function load(key)
    touched[key]=os.time()
    if cache[key] then
        if I.spec[key] then cache[key].accepts,cache[key].maxWeight=I.spec[key].accepts,I.spec[key].maxWeight end
        return cache[key]
    end
    local spec=I.spec[key]
    local raw
    if not spec or spec.persist then raw=MySQL.scalar.await('SELECT contents FROM ewe_inventories WHERE inventory_id=?',{key}) end
    local r=raw and I.check(json.decode(raw),'FAILED')
    if not r then
        I.check(spec,'MISSING')
        r={id=key,w=spec.w,h=spec.h,items={},rev=0,player=spec.player}
        if spec.player then
            r.slots=I.slots
            for _,v in ipairs(C.Starter) do I.add(r,v.Item,v.Quantity or 1,v.Metadata) end
        end
        if spec.persist then I.check(MySQL.transaction.await({write(r)}),'FAILED') end
    end
    if r.player then r.slots=I.slots end
    if spec then r.accepts,r.maxWeight=spec.accepts,spec.maxWeight end
    cache[key]=r
    return r
end
function I.key(id)
    if type(id)=='number' then return I.check(I.players[id],'NOT_READY') end
    I.check(type(id)=='string' and #id<=160 and id:match('^[%w_:-]+$'))
    return id
end
function I.failure(err)
    if type(err)=='string' and err:match('^[A-Z_]+$') then return false,err end
    print('[ewe-inventory] '..tostring(err))
    return false,'FAILED'
end
-- Reserve both roots before yielding. Only publish copies after a successful commit.
function I.run(a,b,action,actor,fn,detail,additional)
    if not ready then return false,'NOT_READY' end
    local ok,x,y=pcall(function() return I.key(a),I.key(b or a) end)
    if not ok then return I.failure(x) end
    local untilTime=GetGameTimer()+5000
    while locks[x] or locks[y] do
        if GetGameTimer()>untilTime then return false,'BUSY' end
        Wait(10)
    end
    locks[x],locks[y]=true,true
    local success,result=pcall(function()
        local left=I.copy(load(x))
        local right=x==y and left or I.copy(load(y))
        if I.sample and action and action~='flush' then I.sample(left) if left~=right then I.sample(right) end end
        local value=fn(left,right)
        if not action then return value end
        if action=='move' and value=='layout' and x==y then action='layout' end
        local queries={}
        local function stage(r)
            if action=='move' or action=='give' or action=='drop' or action=='add' then I.validateWeight(r) end
            if action~='flush' then r.rev=r.rev+1 end
            if action~='layout' and (not I.spec[r.id] or I.spec[r.id].persist) then queries[#queries+1]=write(r) end
        end
        stage(left)
        if left~=right then stage(right) end
        if C.Audit and action~='sync' and action~='layout' and action~='flush' then
            queries[#queries+1]={query='INSERT INTO ewe_inventory_logs(actor,action_name,detail) VALUES(?,?,?)',
                values={tostring(actor or 'server'),action,json.encode({from=x,to=y,data=detail})}}
        end
        -- Keep cash movement, account balances and ledger entries in one commit.
        for _,query in ipairs(additional or {}) do queries[#queries+1]=query end
        if #queries>0 then I.check(MySQL.transaction.await(queries),'FAILED') end
        cache[x],cache[y]=left,right
        if action=='layout' then dirty[x]=true else dirty[x],dirty[y]=nil,nil end
        return value
    end)
    locks[x],locks[y]=nil,nil
    if not success then return I.failure(result) end
    if action and action~='flush' and I.changed then
        local sent,err=pcall(I.changed,x,y,action)
        if not sent then print('Inventory refresh: '..tostring(err)) end
    end
    return true,result
end
function I.read(id,fn)
    local ok,value=I.run(id,nil,nil,nil,fn)
    if ok then return value end
    return nil,value
end
function I.forget(key)
    if locks[key] then return false end
    dirty[key]=nil
    cache[key],touched[key],I.spec[key]=nil,nil,nil
    return true
end
function I.flush(key)
    if dirty[key] then return I.run(key,nil,'flush',key,function() end) end
end
CreateThread(function()
    while true do
        Wait(2000)
        for key in pairs(dirty) do I.flush(key) end
    end
end)
AddEventHandler('onResourceStop',function(name)
    if name~=GetCurrentResourceName() then return end
    for key in pairs(dirty) do
        if not locks[key] and (not I.spec[key] or I.spec[key].persist) then
            MySQL.update(upsert,{key,encode(cache[key])})
        end
    end
end)
CreateThread(function()
    while true do
        Wait(60000)
        local active={}
        for _,id in pairs(I.players) do active[id]=true end
        for _,id in pairs(I.views) do active[id]=true end
        for key,last in pairs(touched) do
            if not dirty[key] and not locks[key] and not active[key] and os.time()-last>300 and (not I.spec[key] or I.spec[key].persist) then
                cache[key],touched[key]=nil,nil
            end
        end
    end
end)
MySQL.ready(function()
    for q in LoadResourceFile(GetCurrentResourceName(),'sql/schema.sql'):gmatch('([^;]+);') do MySQL.query.await(q) end
    prefix=MySQL.scalar.await('SELECT UUID()')
    ready=true
    while not I.start do Wait(0) end
    I.start()
end)
