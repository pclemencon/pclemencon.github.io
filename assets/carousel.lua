

local compteur = 0

-- Rapport largeur/hauteur d'une image locale (nil si illisible : image distante, format inconnu…)
local function rapport_image(src)
  if src:match("^%a+://") then return nil end
  local base = src:sub(1, 1) == "/" and quarto.project.directory
    or pandoc.path.directory(quarto.doc.input_file)
  local f = io.open(pandoc.path.join({ base, src }), "rb")
  if not f then return nil end
  local contenu = f:read("a"); f:close()
  local ok, taille = pcall(pandoc.image.size, contenu)
  if not ok or not taille or taille.height == 0 then return nil end
  return taille.width / taille.height
end

local function legende_html(inlines)
  if inlines == nil or #inlines == 0 then return "" end
  local html = pandoc.write(pandoc.Pandoc({ pandoc.Plain(inlines) }), "html")
  return (html:gsub("%s+$", ""))
end

local function collecter(blocs)
  local items = {}
  for _, bloc in ipairs(blocs) do
    if bloc.t == "Figure" then
      local image
      bloc:walk({ Image = function(img) image = image or img end })
      if image then
        local leg = bloc.caption and bloc.caption.long or {}
        local inl = {}
        if #leg > 0 then inl = pandoc.utils.blocks_to_inlines(leg) end
        table.insert(items, { image = image, legende = inl })
      end
    else
      bloc:walk({ Image = function(img)
        table.insert(items, { image = img, legende = img.caption })
      end })
    end
  end
  return items
end

local function Div(div)
  if not div.classes:includes("carousel") then return nil end
  if not quarto.doc.is_format("html") then return nil end

  local items = collecter(div.content)
  if #items == 0 then return nil end

  compteur = compteur + 1
  local id = div.identifier ~= "" and div.identifier or ("carrousel-" .. compteur)

  local autoplay = div.attributes["autoplay"] ~= "false"
  local intervalle = div.attributes["interval"] or "5000"
  local ride = autoplay and ' data-bs-ride="carousel"' or ''
  local interval_attr = autoplay and (' data-bs-interval="' .. intervalle .. '"') or ' data-bs-interval="false"'

  -- Format du cadre : ratio="5/1", ratio="1.5" ou ratio="auto" (= image la plus large du bloc)
  local style = ''
  local ratio = div.attributes["ratio"]
  if ratio == "auto" then
    local max = nil
    for _, it in ipairs(items) do
      local r = rapport_image(it.image.src)
      if r and (max == nil or r > max) then max = r end
    end
    if max then style = string.format(' style="--ratio: %.4f"', max) end
  elseif ratio and (ratio:match("^%d+%.?%d*$") or ratio:match("^%d+%.?%d*%s*/%s*%d+%.?%d*$")) then
    style = ' style="--ratio: ' .. ratio .. '"'
  end

  local sortie = {}
  table.insert(sortie, pandoc.RawBlock("html",
    '<div id="' .. id .. '" class="carousel slide carrousel"' .. ride .. style ..
    ' data-bs-pause="hover" data-bs-touch="true">'))

  -- points de navigation
  local points = { '<div class="carousel-indicators">' }
  for i = 1, #items do
    local actif = (i == 1) and ' class="active" aria-current="true"' or ''
    table.insert(points, '<button type="button" data-bs-target="#' .. id ..
      '" data-bs-slide-to="' .. (i - 1) .. '"' .. actif ..
      ' aria-label="Photo ' .. i .. '"></button>')
  end
  table.insert(points, '</div><div class="carousel-inner">')
  table.insert(sortie, pandoc.RawBlock("html", table.concat(points)))

  -- diapositives : les images restent des images Pandoc, Quarto gère les chemins
  for i, it in ipairs(items) do
    local actif = (i == 1) and " active" or ""
    table.insert(sortie, pandoc.RawBlock("html",
      '<div class="carousel-item' .. actif .. '"' .. interval_attr .. '>'))
    local img = it.image:clone()
    img.caption = {}
    img.attributes["alt"] = pandoc.utils.stringify(it.legende)
    img.attributes["loading"] = (i == 1) and "eager" or "lazy"
    img.classes:insert("nolightbox")
    table.insert(sortie, pandoc.Plain({ img }))
    table.insert(sortie, pandoc.RawBlock("html",
      '<div class="legende">' .. legende_html(it.legende) .. '</div></div>'))
  end

  -- flèches
  table.insert(sortie, pandoc.RawBlock("html",
    '</div>' ..
    '<button class="carousel-control-prev" type="button" data-bs-target="#' .. id ..
    '" data-bs-slide="prev"><span class="carousel-control-prev-icon" aria-hidden="true"></span>' ..
    '<span class="visually-hidden">Précédente</span></button>' ..
    '<button class="carousel-control-next" type="button" data-bs-target="#' .. id ..
    '" data-bs-slide="next"><span class="carousel-control-next-icon" aria-hidden="true"></span>' ..
    '<span class="visually-hidden">Suivante</span></button>' ..
    '</div>'))

  return sortie
end

return { { Div = Div } }
