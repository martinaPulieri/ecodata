"""Rebuild the data-free Word report styling asset using python-docx."""
from pathlib import Path
from docx import Document
from docx.shared import Inches, Pt, RGBColor
from docx.enum.style import WD_STYLE_TYPE
from docx.oxml import OxmlElement
from docx.oxml.ns import qn

document = Document()
section = document.sections[0]
section.page_width = Inches(8.2677)
section.page_height = Inches(11.6929)
section.top_margin = section.bottom_margin = Inches(0.67)
section.left_margin = section.right_margin = Inches(0.67)
for name in ["Normal", "Body Text", "First Paragraph", "Compact"]:
    style = document.styles[name] if name in document.styles else document.styles.add_style(name, WD_STYLE_TYPE.PARAGRAPH)
    style.font.name = "Arial"
    style.font.size = Pt(10)
    style.paragraph_format.space_after = Pt(6)
    style.paragraph_format.line_spacing = 1.15
for name, size in [("Heading 1", 24), ("Heading 2", 15), ("Heading 3", 11)]:
    style = document.styles[name]
    style.font.name = "Georgia" if name == "Heading 1" else "Arial"
    style.font.size = Pt(size)
    style.font.color.rgb = RGBColor.from_string("28634A")
    style.paragraph_format.keep_with_next = True
    style.paragraph_format.space_before = Pt(12)
    style.paragraph_format.space_after = Pt(6)
style = document.styles.add_style("Source Code", WD_STYLE_TYPE.PARAGRAPH)
style.font.name = "Consolas"
style.font.size = Pt(8)
style.paragraph_format.line_spacing = 1
style.paragraph_format.space_after = Pt(4)
style.paragraph_format.keep_together = False
wrap = OxmlElement("w:wordWrap")
wrap.set(qn("w:val"), "0")
style.element.get_or_add_pPr().append(wrap)

# Pandoc assigns this named style to native tables in every Word export.
table_style = document.styles.add_style("Table", WD_STYLE_TYPE.TABLE)
table_style.font.name = "Arial"
table_style.font.size = Pt(9)
table_style.paragraph_format.space_after = Pt(4)
table_style.paragraph_format.line_spacing = 1.05
properties = OxmlElement("w:tblPr")
borders = OxmlElement("w:tblBorders")
for edge in ("top", "bottom", "insideH"):
    border = OxmlElement("w:" + edge)
    for key, value in (("val", "single"), ("sz", "4"), ("color", "DCE5DF")):
        border.set(qn("w:" + key), value)
    borders.append(border)
properties.append(borders)
cell_margins = OxmlElement("w:tblCellMar")
for edge in ("top", "left", "bottom", "right"):
    margin = OxmlElement("w:" + edge)
    margin.set(qn("w:w"), "80")
    margin.set(qn("w:type"), "dxa")
    cell_margins.append(margin)
properties.append(cell_margins)
table_style.element.append(properties)
row_properties = OxmlElement("w:trPr")
row_properties.append(OxmlElement("w:cantSplit"))
table_style.element.append(row_properties)
first_row = OxmlElement("w:tblStylePr")
first_row.set(qn("w:type"), "firstRow")
run_properties = OxmlElement("w:rPr")
run_properties.append(OxmlElement("w:b"))
first_row.append(run_properties)
cell_properties = OxmlElement("w:tcPr")
shading = OxmlElement("w:shd")
shading.set(qn("w:fill"), "F0F5F1")
cell_properties.append(shading)
first_row.append(cell_properties)
table_style.element.append(first_row)
document.save(Path(__file__).resolve().parents[1] / "inst/reports/cleaning-report-reference.docx")
