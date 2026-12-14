import bpy
B='D:/Temp/claude/s/992638834499/scratchpad/sculpt/fin/'
for t,w,h,name in (('w',1920,1080,'tank_sculpt_wide'),('t',1080,1920,'tank_sculpt_upright')):
    s=bpy.data.scenes.new(t); s.render.resolution_x=w; s.render.resolution_y=h; s.render.fps=30; s.frame_start=1; s.frame_end=201
    s.view_settings.view_transform='Standard'; ed=s.sequence_editor_create()
    st=ed.strips.new_image('i',B+f'{t}_0001.png',1,1)
    for i in range(2,202): st.elements.append(f'{t}_{i:04d}.png')
    st.frame_final_duration=201
    im=s.render.image_settings
    try: im.media_type='VIDEO'
    except Exception as e: print('B',e)
    im.file_format='FFMPEG'; f=s.render.ffmpeg; f.format='MPEG4'; f.codec='H264'; f.constant_rate_factor='HIGH'; f.ffmpeg_preset='GOOD'; f.gopsize=15; f.audio_codec='NONE'
    s.render.filepath='D:/ordnance/videos/'+name+'.mp4'; s.render.use_file_extension=False
    bpy.ops.render.render(animation=True,scene=t); print('B done',name)
