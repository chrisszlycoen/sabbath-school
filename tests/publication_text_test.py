"""Regression tests for destination offsets and damaged PDF text."""
import sys
from pathlib import Path
import unittest
from pypdf import PdfWriter, PdfReader
import io
import tempfile
from pypdf.annotations import Link
from pypdf.generic import ArrayObject, DecodedStreamObject, DictionaryObject, NameObject

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
from publication_text import clean_text, extract_contents, quality_issues, text_pages


class PublicationTextTests(unittest.TestCase):
    def test_pdf_destinations_override_printed_page_numbers_and_preserve_hierarchy(self):
        writer = PdfWriter()
        for _ in range(10):
            writer.add_blank_page(width=200, height=300)
        writer.add_outline_item('Umutwe 1 — Urukundo ........ 1', 4)
        parent = writer.add_outline_item('Igice cya 2 — Kwihana', 8)
        writer.add_outline_item('Isengesho', 9, parent=parent)
        output = io.BytesIO()
        writer.write(output)
        contents = extract_contents(PdfReader(output), [''] * 10)
        self.assertEqual([c['page'] for c in contents], [5, 9, 10])
        self.assertEqual(contents[0]['title'], 'Umutwe 1 — Urukundo')
        self.assertEqual(contents[-1]['level'], 1)

    def test_fallback_ignores_contents_rows_and_repeated_running_headers(self):
        writer = PdfWriter()
        pages = ['IGICE CYA 1 — URUKUNDO ........ 1\nIGICE CYA 2 — KWIZERA ........ 5',
                 '2\nIGICE CYA 1 — URUKUNDO\nAmagambo yanditswe.',
                 'IGICE CYA 1 — URUKUNDO\nAmagambo akomeza.',
                 'IGICE CYA 2\nKWIZERA IMANA\nAmagambo yanditswe.']
        for _ in pages:
            writer.add_blank_page(width=200, height=300)
        output = io.BytesIO()
        writer.write(output)
        contents = extract_contents(PdfReader(output), pages)
        self.assertEqual([c['page'] for c in contents], [2, 4])
        self.assertEqual(contents[-1]['title'], 'IGICE CYA 2 — KWIZERA IMANA')

    def test_layout_cleanup_preserves_words_and_marks_unknown_characters(self):
        self.assertEqual(clean_text('Imi\u00ad\n   rimo\u00a0ﬁte'), 'Imirimo fite')
        for damaged in ['Imana\ufffd', 'Imana\ue000', 'Imana\x02', 'Itorero â€™']:
            self.assertTrue(quality_issues(damaged), damaged)
        self.assertFalse(quality_issues('Urukundo rw’Imana — Kwizera.'))

    def test_printed_toc_hyperlinks_join_wrapped_titles_and_resolve_actual_pages(self):
        with tempfile.TemporaryDirectory() as folder:
            pdf = Path(folder) / 'linked-contents.pdf'
            writer = PdfWriter()
            for _ in range(4):
                writer.add_blank_page(width=600, height=800)
            font = DictionaryObject({NameObject('/Type'): NameObject('/Font'),
                                     NameObject('/Subtype'): NameObject('/Type1'),
                                     NameObject('/BaseFont'): NameObject('/Helvetica')})
            writer.pages[0][NameObject('/Resources')] = DictionaryObject({
                NameObject('/Font'): DictionaryObject({NameObject('/F1'): font})})
            commands = []
            for title, y, dest in [
                ('IGICE CYA 1 - UMUTWE MUREMURE', 700, 1),
                ('WANDITSWE KU MIRONGO IBIRI ........ 1', 680, 1),
                ('IGICE CYA 2 - KWIZERA ........ 5', 640, 2),
                ('IGICE CYA 3 - URUKUNDO ........ 9', 600, 3),
            ]:
                commands.append(f'BT /F1 12 Tf 60 {y} Td ({title}) Tj ET')
                link = writer.add_annotation(0, Link(rect=(58, y - 3, 550, y + 17), target_page_index=dest))
                link[NameObject('/Dest')] = ArrayObject([writer.pages[dest].indirect_reference, NameObject('/Fit')])
            stream = DecodedStreamObject()
            stream.set_data('\n'.join(commands).encode('ascii'))
            writer.pages[0][NameObject('/Contents')] = writer._add_object(stream)
            writer.write(pdf)
            reader = PdfReader(pdf)
            contents = extract_contents(reader, text_pages(pdf, 4), pdf)
            self.assertEqual([entry['page'] for entry in contents], [2, 3, 4])
            self.assertEqual(contents[0]['title'],
                             'IGICE CYA 1 - UMUTWE MUREMURE WANDITSWE KU MIRONGO IBIRI')


if __name__ == '__main__':
    unittest.main()
