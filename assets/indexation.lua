function Meta(meta)
  if not quarto.doc.is_format("html") then return nil end
  if meta.indexer == true then return nil end
  quarto.doc.include_text("in-header",
    '<meta name="robots" content="noindex, noai, noimageai">')
  return nil
end