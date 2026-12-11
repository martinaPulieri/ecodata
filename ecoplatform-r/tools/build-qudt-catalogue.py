"""Build the offline review projection from an official, versioned QUDT Turtle.

Usage: python tools/build-qudt-catalogue.py INPUT.ttl inst/qudt VERSION
Build dependency: rdflib (no Python/RDF dependency is needed by the app).
Only identifiers, labels, symbols and deprecation metadata are projected.
UCUM codes/conversion data are deliberately not included in this projection.
"""
import hashlib
import json
import sys
from pathlib import Path
from rdflib import Graph, Namespace, RDF, RDFS, OWL

source, destination, version = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
graph = Graph().parse(source, format="turtle")
Q = Namespace("http://qudt.org/schema/qudt/")
SKOS = Namespace("http://www.w3.org/2004/02/skos/core#")
DCT = Namespace("http://purl.org/dc/terms/")
ontology = f"http://qudt.org/{version}/vocab/unit"
if not any(str(s) == ontology for s in graph.subjects(RDF.type, OWL.Ontology)):
    raise ValueError("The RDF ontology does not match the requested release")
subjects = sorted({s for s in graph.subjects() if str(s).startswith("http://qudt.org/vocab/unit/")})
units, terms = [], []
for subject in subjects:
    labels = sorted(graph.objects(subject, RDFS.label), key=lambda x: (str(x.language or ""), str(x)))
    if not labels:
        continue
    preferred = next((str(x) for lang in ("en", "en-US", "") for x in labels if (x.language or "") == lang), str(labels[0]))
    symbols = sorted(str(x) for x in graph.objects(subject, Q.symbol))
    deprecated = any(str(x).lower() in ("true", "1") for x in graph.objects(subject, OWL.deprecated)) or bool(list(graph.objects(subject, Q.deprecatedInVersion)))
    replacements = sorted(str(x) for x in graph.objects(subject, DCT.isReplacedBy))
    units.append(dict(uri=str(subject), label=preferred, symbol=" | ".join(symbols), deprecated=deprecated, replacement=" | ".join(replacements)))
    for prop, kind in ((Q.symbol, "symbol"), (Q.altSymbol, "alt_symbol"), (RDFS.label, "label"), (SKOS.altLabel, "alt_label")):
        for value in sorted(graph.objects(subject, prop), key=str):
            terms.append(dict(uri=str(subject), text=str(value), kind=kind, language=value.language or ""))
if len(units) < 2000:
    raise ValueError("Incomplete QUDT vocabulary")
destination.mkdir(parents=True, exist_ok=True)
payload = (json.dumps(dict(units=units, terms=terms), ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
(destination / "catalogue.json").write_bytes(payload)
manifest = dict(version=version, source_url=f"https://qudt.org/{version}/vocab/unit", source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(), catalogue_sha256=hashlib.sha256(payload).hexdigest(), units=len(units), terms=len(terms), attribution="Derived from QUDT.org. Projection of unit identifiers, symbols, labels and deprecation metadata; not the complete ontology.", license="CC BY 4.0", license_url="https://creativecommons.org/licenses/by/4.0/", builder="tools/build-qudt-catalogue.py", parser="rdflib", fields=["uri", "symbol", "altSymbol", "label", "altLabel", "deprecated", "deprecatedInVersion", "isReplacedBy"])
(destination / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
print(f"QUDT {version}: {len(units)} units, {len(terms)} terms")
