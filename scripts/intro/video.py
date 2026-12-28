"""Une los cuadros en el video del juego. Uso: blender -b --factory-startup -P video.py -- carpeta_de_cuadros salida.ogv kbps (13000)"""
import bpy, os, sys
src, out, rate = sys.argv[-3:]
S = bpy.context.scene; r = S.render
files = sorted(f for f in os.listdir(src) if f.endswith('.png'))
ed = S.sequence_editor_create(); st = ed.strips.new_image('i', os.path.join(src, files[0]), 1, 1)
for f in files[1:]: st.elements.append(f)
st.frame_final_duration = len(files)
S.frame_start, S.frame_end = 1, len(files)
r.fps = 60; r.resolution_x, r.resolution_y, r.resolution_percentage = 2048, 864, 100
S.view_settings.view_transform = 'Standard'; r.use_sequencer = True
r.image_settings.media_type = 'VIDEO'; r.image_settings.file_format = 'FFMPEG'
f = r.ffmpeg; f.format, f.codec, f.audio_codec = 'OGG', 'THEORA', 'NONE'
f.constant_rate_factor = 'NONE'; f.video_bitrate = int(rate); f.maxrate = int(rate) * 2; f.minrate = 0; f.buffersize = 8000; f.gopsize = 60
r.filepath = out; r.use_file_extension = False
bpy.ops.render.render(animation=True)
