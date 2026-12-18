"""Rebuild the offline assets from npm pack --ignore-scripts archives in .build."""
import base64
import hashlib
import pathlib
import tarfile

root = pathlib.Path(__file__).resolve().parents[1]
vendor = root / 'Sources/Keen/Resources/vendor'


def package(name, checksum):
    path = root / '.build' / (name + '.tgz')
    digest = base64.b64encode(hashlib.sha512(path.read_bytes()).digest()).decode()
    if digest != checksum:
        raise ValueError(f'Unexpected npm archive: {name}')
    return tarfile.open(path)


def copy(archive, target, *entries):
    parts = []
    for entry in entries:
        text = archive.extractfile('package/' + entry).read().decode()
        if entry == 'plantuml.js':
            # Bind the pinned module's export for the inline module bootstrap.
            assert text.rstrip().endswith('export{C as render,D as renderToString};')
            text += '\nconst keenRenderUML = D;'
        if ((target.endswith('.js') and '</script' in text.lower())
                or (target.endswith('.css') and '</style' in text.lower())):
            raise ValueError(f'Unsafe inline asset: {entry}')
        parts.append(text.replace('\r\n', '\n').strip())
    (vendor / target).write_text('\n'.join(parts) + '\n')


with package('js-yaml-5.6.0', 'fF1WnlbTX3gxmLf3gjj8qXnXFVMA1E7UcYQeUhI+FwyvAVE5kxaGqJWBIqBVyyxItIGfo3wU3xRzBJxR6iSG1g==') as archive:
    copy(archive, 'js-yaml.min.js', 'dist/browser/js-yaml.umd.min.js')
    copy(archive, 'js-yaml-LICENSE', 'LICENSE')

with package('highlightjs-cdn-assets-11.13.0', 'MLjGCvvXhQmBPuCFA0UWl7FGwL8mAsHASG6XJ2PdEq2ZGy/bVwEZRejnUIWzvfbtxUFR0ULNYU0jaw6pHjYJPg==') as archive:
    extra = ['dart', 'powershell', 'groovy', 'scala', 'dockerfile', 'nginx']
    copy(archive, 'highlight.min.js', 'highlight.min.js', *(f'languages/{name}.min.js' for name in extra))
    copy(archive, 'highlight.min.css', 'styles/github.min.css')
    copy(archive, 'highlight-LICENSE', 'LICENSE')

with package('plantuml-core-1.2026.10', 'm67zsiUiJGAUfrk7xM2i3b9Y8HPefXder+v7STblGZgW96GUOnJTCBfJAX1d9ElDzV9d7zrEJO9S7/FHfkaGMg==') as archive:
    copy(archive, 'plantuml.js', 'plantuml.js')
    copy(archive, 'plantuml-deps.js', 'viz-global.js', 'themes.js', 'openiconic.js', 'emoji.js')
    copy(archive, 'plantuml-LICENSE', 'LICENSE')
