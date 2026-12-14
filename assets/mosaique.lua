--[[
  mosaique.lua — transforme un bloc

      ::: {.mosaique}
      ![Légende 1](images/a.jpg)

      ![Légende 2](images/b.jpg)

      ![Légende 3](images/c.jpg)
      :::

  en mosaïque « justifiée » : les images sont rangées en lignes qui
  remplissent toute la largeur ; chaque image garde ses proportions
  et le bloc forme un rectangle net.
  Un clic sur une image l'ouvre en grand ; flèches pour passer aux autres.

  Option facultative :
      ::: {.mosaique images="4"}    environ 4 images par rangée (défaut 3)

  Tu n'as normalement jamais besoin de modifier ce fichier.
]]

local compteur = 0

-- Rapport largeur/hauteur d'une image locale (nil si illisible)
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
  if not div.classes:includes("mosaique") then return nil end
  if not quarto.doc.is_format("html") then return nil end

  local items = collecter(div.content)
  if #items == 0 then return nil end

  compteur = compteur + 1
  local groupe = "mosaique-" .. compteur

  -- Nombre d'images « paysage 3:2 » par rangée (défaut 3) ; option images="4"
  local cible = (tonumber(div.attributes["images"]) or 3) * 1.5

  -- 1) préparer chaque tuile et son format
  local tuiles = {}
  for _, it in ipairs(items) do
    local r = rapport_image(it.image.src) or 1.5
    local img = it.image:clone()
    img.caption = it.legende
    local texte = pandoc.utils.stringify(it.legende)
    img.attributes["alt"] = texte
    img.attributes["group"] = groupe           -- navigation entre les images en plein écran
    img.classes:insert("lightbox")             -- clic = affichage en grand
    img.attributes["loading"] = "lazy"
    table.insert(tuiles, { r = r, span = pandoc.Span({ img }, pandoc.Attr("", { "tuile" },
      { style = string.format("--r: %.4f", r) })) })
  end

  -- 2) répartir en rangées dont la somme des formats approche la cible
  local rangees, courante, somme = {}, {}, 0
  for _, t in ipairs(tuiles) do
    table.insert(courante, t); somme = somme + t.r
    if somme >= cible then
      table.insert(rangees, { tuiles = courante, somme = somme }); courante, somme = {}, 0
    end
  end
  if #courante > 0 then
    -- dernière rangée trop courte : on la fusionne avec la précédente
    if #rangees > 0 and somme < cible * 0.6 then
      local prec = rangees[#rangees]
      for _, t in ipairs(courante) do table.insert(prec.tuiles, t) end
    else
      table.insert(rangees, { tuiles = courante, somme = somme })
    end
  end

  -- 3) produire le HTML : une rangée = une ligne flexible
  local blocs = {}
  for _, rg in ipairs(rangees) do
    local spans = {}
    for _, t in ipairs(rg.tuiles) do table.insert(spans, t.span) end
    table.insert(blocs, pandoc.Div({ pandoc.Plain(spans) }, pandoc.Attr("", { "rangee" })))
  end
  return pandoc.Div(blocs, pandoc.Attr(div.identifier, { "mosaique" }))
end

return { { Div = Div } }
