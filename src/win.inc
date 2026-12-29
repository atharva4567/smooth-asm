; Written by tools/bindings.py. Do not change it by hand.
%ifndef WIN_INC
%define WIN_INC
APPBARDATA_size equ 48
APPBARDATA.cb_size equ 0
APPBARDATA.h_wnd equ 8
APPBARDATA.u_callback_message equ 16
APPBARDATA.u_edge equ 20
APPBARDATA.rc equ 24
APPBARDATA.l_param equ 40
RECT_size equ 16
RECT.left equ 0
RECT.top equ 4
RECT.right equ 8
RECT.bottom equ 12
BITMAP_size equ 32
BITMAP.bm_type equ 0
BITMAP.bm_width equ 4
BITMAP.bm_height equ 8
BITMAP.bm_width_bytes equ 12
BITMAP.bm_planes equ 16
BITMAP.bm_bits_pixel equ 18
BITMAP.bm_bits equ 24
BITMAPINFOHEADER_size equ 40
BITMAPINFOHEADER.bi_size equ 0
BITMAPINFOHEADER.bi_width equ 4
BITMAPINFOHEADER.bi_height equ 8
BITMAPINFOHEADER.bi_planes equ 12
BITMAPINFOHEADER.bi_bit_count equ 14
BITMAPINFOHEADER.bi_compression equ 16
BITMAPINFOHEADER.bi_size_image equ 20
BITMAPINFOHEADER.bi_x_pels_per_meter equ 24
BITMAPINFOHEADER.bi_y_pels_per_meter equ 28
BITMAPINFOHEADER.bi_clr_used equ 32
BITMAPINFOHEADER.bi_clr_important equ 36
CANDIDATEFORM_size equ 32
CANDIDATEFORM.dw_index equ 0
CANDIDATEFORM.dw_style equ 4
CANDIDATEFORM.pt_current_pos equ 8
CANDIDATEFORM.rc_area equ 16
POINT_size equ 8
POINT.x equ 0
POINT.y equ 4
COMPOSITIONFORM_size equ 28
COMPOSITIONFORM.dw_style equ 0
COMPOSITIONFORM.pt_current_pos equ 4
COMPOSITIONFORM.rc_area equ 12
COPYDATASTRUCT_size equ 24
COPYDATASTRUCT.dw_data equ 0
COPYDATASTRUCT.cb_data equ 8
COPYDATASTRUCT.lp_data equ 16
Color_size equ 4
Color.a equ 0
Color.r equ 1
Color.g equ 2
Color.b equ 3
D2D1_ARC_SEGMENT_size equ 28
D2D1_ARC_SEGMENT.point equ 0
D2D1_ARC_SEGMENT.size equ 8
D2D1_ARC_SEGMENT.rotation_angle equ 16
D2D1_ARC_SEGMENT.sweep_direction equ 20
D2D1_ARC_SEGMENT.arc_size equ 24
Vector2_size equ 8
Vector2.x equ 0
Vector2.y equ 4
D2D_SIZE_F_size equ 8
D2D_SIZE_F.width equ 0
D2D_SIZE_F.height equ 4
D2D1_BEZIER_SEGMENT_size equ 24
D2D1_BEZIER_SEGMENT.point1 equ 0
D2D1_BEZIER_SEGMENT.point2 equ 8
D2D1_BEZIER_SEGMENT.point3 equ 16
D2D1_BITMAP_BRUSH_PROPERTIES1_size equ 12
D2D1_BITMAP_BRUSH_PROPERTIES1.extend_mode_x equ 0
D2D1_BITMAP_BRUSH_PROPERTIES1.extend_mode_y equ 4
D2D1_BITMAP_BRUSH_PROPERTIES1.interpolation_mode equ 8
D2D1_BITMAP_PROPERTIES1_size equ 32
D2D1_BITMAP_PROPERTIES1.pixel_format equ 0
D2D1_BITMAP_PROPERTIES1.dpi_x equ 8
D2D1_BITMAP_PROPERTIES1.dpi_y equ 12
D2D1_BITMAP_PROPERTIES1.bitmap_options equ 16
D2D1_BITMAP_PROPERTIES1.color_context equ 24
D2D1_PIXEL_FORMAT_size equ 8
D2D1_PIXEL_FORMAT.format equ 0
D2D1_PIXEL_FORMAT.alpha_mode equ 4
D2D1_BRUSH_PROPERTIES_size equ 28
D2D1_BRUSH_PROPERTIES.opacity equ 0
D2D1_BRUSH_PROPERTIES.transform equ 4
Matrix3x2_size equ 24
Matrix3x2.m11 equ 0
Matrix3x2.m12 equ 4
Matrix3x2.m21 equ 8
Matrix3x2.m22 equ 12
Matrix3x2.m31 equ 16
Matrix3x2.m32 equ 20
D2D1_COLOR_F_size equ 16
D2D1_COLOR_F.r equ 0
D2D1_COLOR_F.g equ 4
D2D1_COLOR_F.b equ 8
D2D1_COLOR_F.a equ 12
D2D1_ELLIPSE_size equ 16
D2D1_ELLIPSE.point equ 0
D2D1_ELLIPSE.radius_x equ 8
D2D1_ELLIPSE.radius_y equ 12
D2D1_GRADIENT_STOP_size equ 20
D2D1_GRADIENT_STOP.position equ 0
D2D1_GRADIENT_STOP.color equ 4
D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES_size equ 16
D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES.start_point equ 0
D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES.end_point equ 8
D2D1_ROUNDED_RECT_size equ 24
D2D1_ROUNDED_RECT.rect equ 0
D2D1_ROUNDED_RECT.radius_x equ 16
D2D1_ROUNDED_RECT.radius_y equ 20
D2D_RECT_F_size equ 16
D2D_RECT_F.left equ 0
D2D_RECT_F.top equ 4
D2D_RECT_F.right equ 8
D2D_RECT_F.bottom equ 12
D2D1_STROKE_STYLE_PROPERTIES_size equ 28
D2D1_STROKE_STYLE_PROPERTIES.start_cap equ 0
D2D1_STROKE_STYLE_PROPERTIES.end_cap equ 4
D2D1_STROKE_STYLE_PROPERTIES.dash_cap equ 8
D2D1_STROKE_STYLE_PROPERTIES.line_join equ 12
D2D1_STROKE_STYLE_PROPERTIES.miter_limit equ 16
D2D1_STROKE_STYLE_PROPERTIES.dash_style equ 20
D2D1_STROKE_STYLE_PROPERTIES.dash_offset equ 24
D2D_SIZE_U_size equ 8
D2D_SIZE_U.width equ 0
D2D_SIZE_U.height equ 4
DEVPROPKEY_size equ 20
DEVPROPKEY.fmtid equ 0
DEVPROPKEY.pid equ 16
DWM_THUMBNAIL_PROPERTIES_size equ 48
DWM_THUMBNAIL_PROPERTIES.dw_flags equ 0
DWM_THUMBNAIL_PROPERTIES.rc_destination equ 4
DWM_THUMBNAIL_PROPERTIES.rc_source equ 20
DWM_THUMBNAIL_PROPERTIES.opacity equ 36
DWM_THUMBNAIL_PROPERTIES.f_visible equ 40
DWM_THUMBNAIL_PROPERTIES.f_source_client_area_only equ 44
DWRITE_FONT_FEATURE_size equ 8
DWRITE_FONT_FEATURE.name_tag equ 0
DWRITE_FONT_FEATURE.parameter equ 4
DWRITE_HIT_TEST_METRICS_size equ 36
DWRITE_HIT_TEST_METRICS.text_position equ 0
DWRITE_HIT_TEST_METRICS.length equ 4
DWRITE_HIT_TEST_METRICS.left equ 8
DWRITE_HIT_TEST_METRICS.top equ 12
DWRITE_HIT_TEST_METRICS.width equ 16
DWRITE_HIT_TEST_METRICS.height equ 20
DWRITE_HIT_TEST_METRICS.bidi_level equ 24
DWRITE_HIT_TEST_METRICS.is_text equ 28
DWRITE_HIT_TEST_METRICS.is_trimmed equ 32
DWRITE_TEXT_METRICS_size equ 36
DWRITE_TEXT_METRICS.left equ 0
DWRITE_TEXT_METRICS.top equ 4
DWRITE_TEXT_METRICS.width equ 8
DWRITE_TEXT_METRICS.width_including_trailing_whitespace equ 12
DWRITE_TEXT_METRICS.height equ 16
DWRITE_TEXT_METRICS.layout_width equ 20
DWRITE_TEXT_METRICS.layout_height equ 24
DWRITE_TEXT_METRICS.max_bidi_reordering_depth equ 28
DWRITE_TEXT_METRICS.line_count equ 32
DWRITE_TEXT_RANGE_size equ 8
DWRITE_TEXT_RANGE.start_position equ 0
DWRITE_TEXT_RANGE.length equ 4
DWRITE_TRIMMING_size equ 12
DWRITE_TRIMMING.granularity equ 0
DWRITE_TRIMMING.delimiter equ 4
DWRITE_TRIMMING.delimiter_count equ 8
DispatcherQueueOptions_size equ 12
DispatcherQueueOptions.dw_size equ 0
DispatcherQueueOptions.thread_type equ 4
DispatcherQueueOptions.apartment_type equ 8
FILETIME_size equ 8
FILETIME.dw_low_date_time equ 0
FILETIME.dw_high_date_time equ 4
FORMATETC_size equ 32
FORMATETC.cf_format equ 0
FORMATETC.ptd equ 8
FORMATETC.dw_aspect equ 16
FORMATETC.lindex equ 20
FORMATETC.tymed equ 24
WAVEFORMATEX_size equ 20
WAVEFORMATEX.w_format_tag equ 0
WAVEFORMATEX.n_channels equ 2
WAVEFORMATEX.n_samples_per_sec equ 4
WAVEFORMATEX.n_avg_bytes_per_sec equ 8
WAVEFORMATEX.n_block_align equ 12
WAVEFORMATEX.w_bits_per_sample equ 14
WAVEFORMATEX.cb_size equ 16
ICONINFO_size equ 32
ICONINFO.f_icon equ 0
ICONINFO.x_hotspot equ 4
ICONINFO.y_hotspot equ 8
ICONINFO.hbm_mask equ 16
ICONINFO.hbm_color equ 24
SIZE_size equ 8
SIZE.cx equ 0
SIZE.cy equ 4
Size_size equ 8
Size.width equ 0
Size.height equ 4
D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES_size equ 24
D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES.center equ 0
D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES.gradient_origin_offset equ 8
D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES.radius_x equ 16
D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES.radius_y equ 20
D2D1_STROKE_STYLE_PROPERTIES1_size equ 32
D2D1_STROKE_STYLE_PROPERTIES1.start_cap equ 0
D2D1_STROKE_STYLE_PROPERTIES1.end_cap equ 4
D2D1_STROKE_STYLE_PROPERTIES1.dash_cap equ 8
D2D1_STROKE_STYLE_PROPERTIES1.line_join equ 12
D2D1_STROKE_STYLE_PROPERTIES1.miter_limit equ 16
D2D1_STROKE_STYLE_PROPERTIES1.dash_style equ 20
D2D1_STROKE_STYLE_PROPERTIES1.dash_offset equ 24
D2D1_STROKE_STYLE_PROPERTIES1.transform_type equ 28
D2D1_BITMAP_PROPERTIES_size equ 16
D2D1_BITMAP_PROPERTIES.pixel_format equ 0
D2D1_BITMAP_PROPERTIES.dpi_x equ 8
D2D1_BITMAP_PROPERTIES.dpi_y equ 12
STGMEDIUM_size equ 24
STGMEDIUM.tymed equ 0
STGMEDIUM.u equ 8
STGMEDIUM.p_unk_for_release equ 16
STGMEDIUM_0_size equ 8
STGMEDIUM_0.raw equ 0
POINTL_size equ 8
POINTL.x equ 0
POINTL.y equ 4
TimeSpan_size equ 8
TimeSpan.duration equ 0
INPUT_size equ 40
INPUT.type_ equ 0
INPUT.anonymous equ 8
INPUT_0_size equ 32
INPUT_0.raw equ 0
MOUSEINPUT_size equ 32
MOUSEINPUT.dx equ 0
MOUSEINPUT.dy equ 4
MOUSEINPUT.mouse_data equ 8
MOUSEINPUT.dw_flags equ 12
MOUSEINPUT.time equ 16
MOUSEINPUT.dw_extra_info equ 24
KEYBDINPUT_size equ 24
KEYBDINPUT.w_vk equ 0
KEYBDINPUT.w_scan equ 2
KEYBDINPUT.dw_flags equ 4
KEYBDINPUT.time equ 8
KEYBDINPUT.dw_extra_info equ 16
HARDWAREINPUT_size equ 8
HARDWAREINPUT.u_msg equ 0
HARDWAREINPUT.w_param_l equ 4
HARDWAREINPUT.w_param_h equ 6
PROPERTYKEY_size equ 20
PROPERTYKEY.fmtid equ 0
PROPERTYKEY.pid equ 16
PROPVARIANT_size equ 24
PROPVARIANT.anonymous equ 0
PROPVARIANT_0_size equ 24
PROPVARIANT_0.raw equ 0
PROPVARIANT_0_0_size equ 24
PROPVARIANT_0_0.vt equ 0
PROPVARIANT_0_0.w_reserved1 equ 2
PROPVARIANT_0_0.w_reserved2 equ 4
PROPVARIANT_0_0.w_reserved3 equ 6
PROPVARIANT_0_0.anonymous equ 8
PROPVARIANT_0_0_0_size equ 16
PROPVARIANT_0_0_0.raw equ 0
CY_size equ 8
CY.raw equ 0
CY_0_size equ 8
CY_0.lo equ 0
CY_0.hi equ 4
BSTRBLOB_size equ 16
BSTRBLOB.cb_size equ 0
BSTRBLOB.p_data equ 8
BLOB_size equ 16
BLOB.cb_size equ 0
BLOB.p_blob_data equ 8
CAC_size equ 16
CAC.c_elems equ 0
CAC.p_elems equ 8
CAUB_size equ 16
CAUB.c_elems equ 0
CAUB.p_elems equ 8
CAI_size equ 16
CAI.c_elems equ 0
CAI.p_elems equ 8
CAUI_size equ 16
CAUI.c_elems equ 0
CAUI.p_elems equ 8
CAL_size equ 16
CAL.c_elems equ 0
CAL.p_elems equ 8
CAUL_size equ 16
CAUL.c_elems equ 0
CAUL.p_elems equ 8
CAH_size equ 16
CAH.c_elems equ 0
CAH.p_elems equ 8
CAUH_size equ 16
CAUH.c_elems equ 0
CAUH.p_elems equ 8
CAFLT_size equ 16
CAFLT.c_elems equ 0
CAFLT.p_elems equ 8
CADBL_size equ 16
CADBL.c_elems equ 0
CADBL.p_elems equ 8
CABOOL_size equ 16
CABOOL.c_elems equ 0
CABOOL.p_elems equ 8
CASCODE_size equ 16
CASCODE.c_elems equ 0
CASCODE.p_elems equ 8
CACY_size equ 16
CACY.c_elems equ 0
CACY.p_elems equ 8
CADATE_size equ 16
CADATE.c_elems equ 0
CADATE.p_elems equ 8
CAFILETIME_size equ 16
CAFILETIME.c_elems equ 0
CAFILETIME.p_elems equ 8
CACLSID_size equ 16
CACLSID.c_elems equ 0
CACLSID.p_elems equ 8
CACLIPDATA_size equ 16
CACLIPDATA.c_elems equ 0
CACLIPDATA.p_elems equ 8
CABSTR_size equ 16
CABSTR.c_elems equ 0
CABSTR.p_elems equ 8
CABSTRBLOB_size equ 16
CABSTRBLOB.c_elems equ 0
CABSTRBLOB.p_elems equ 8
CALPSTR_size equ 16
CALPSTR.c_elems equ 0
CALPSTR.p_elems equ 8
CALPWSTR_size equ 16
CALPWSTR.c_elems equ 0
CALPWSTR.p_elems equ 8
CAPROPVARIANT_size equ 16
CAPROPVARIANT.c_elems equ 0
CAPROPVARIANT.p_elems equ 8
DECIMAL_size equ 16
DECIMAL.w_reserved equ 0
DECIMAL.anonymous1 equ 2
DECIMAL.hi32 equ 4
DECIMAL.anonymous2 equ 8
DECIMAL_0_size equ 2
DECIMAL_0.raw equ 0
DECIMAL_0_0_size equ 2
DECIMAL_0_0.scale equ 0
DECIMAL_0_0.sign equ 1
DECIMAL_1_size equ 8
DECIMAL_1.raw equ 0
DECIMAL_1_0_size equ 8
DECIMAL_1_0.lo32 equ 0
DECIMAL_1_0.mid32 equ 4
UiaRect_size equ 32
UiaRect.left equ 0
UiaRect.top equ 8
UiaRect.width equ 16
UiaRect.height equ 24
DateTime_size equ 8
DateTime.universal_time equ 0
Vector3_size equ 12
Vector3.x equ 0
Vector3.y equ 4
Vector3.z equ 8
WICRect_size equ 16
WICRect.x equ 0
WICRect.y equ 4
WICRect.width equ 8
WICRect.height equ 12
KBDLLHOOKSTRUCT_size equ 24
KBDLLHOOKSTRUCT.vk_code equ 0
KBDLLHOOKSTRUCT.scan_code equ 4
KBDLLHOOKSTRUCT.flags equ 8
KBDLLHOOKSTRUCT.time equ 12
KBDLLHOOKSTRUCT.dw_extra_info equ 16
LASTINPUTINFO_size equ 8
LASTINPUTINFO.cb_size equ 0
LASTINPUTINFO.dw_time equ 4
LUID_size equ 8
LUID.low_part equ 0
LUID.high_part equ 4
LUID_AND_ATTRIBUTES_size equ 12
LUID_AND_ATTRIBUTES.luid equ 0
LUID_AND_ATTRIBUTES.attributes equ 8
MEMORYSTATUSEX_size equ 64
MEMORYSTATUSEX.dw_length equ 0
MEMORYSTATUSEX.dw_memory_load equ 4
MEMORYSTATUSEX.ull_total_phys equ 8
MEMORYSTATUSEX.ull_avail_phys equ 16
MEMORYSTATUSEX.ull_total_page_file equ 24
MEMORYSTATUSEX.ull_avail_page_file equ 32
MEMORYSTATUSEX.ull_total_virtual equ 40
MEMORYSTATUSEX.ull_avail_virtual equ 48
MEMORYSTATUSEX.ull_avail_extended_virtual equ 56
MIB_IF_ROW2_size equ 1352
MIB_IF_ROW2.interface_luid equ 0
MIB_IF_ROW2.interface_index equ 8
MIB_IF_ROW2.interface_guid equ 12
MIB_IF_ROW2.alias equ 28
MIB_IF_ROW2.description equ 542
MIB_IF_ROW2.physical_address_length equ 1056
MIB_IF_ROW2.physical_address equ 1060
MIB_IF_ROW2.permanent_physical_address equ 1092
MIB_IF_ROW2.mtu equ 1124
MIB_IF_ROW2.type_ equ 1128
MIB_IF_ROW2.tunnel_type equ 1132
MIB_IF_ROW2.media_type equ 1136
MIB_IF_ROW2.physical_medium_type equ 1140
MIB_IF_ROW2.access_type equ 1144
MIB_IF_ROW2.direction_type equ 1148
MIB_IF_ROW2.interface_and_oper_status_flags equ 1152
MIB_IF_ROW2.oper_status equ 1156
MIB_IF_ROW2.admin_status equ 1160
MIB_IF_ROW2.media_connect_state equ 1164
MIB_IF_ROW2.network_guid equ 1168
MIB_IF_ROW2.connection_type equ 1184
MIB_IF_ROW2.transmit_link_speed equ 1192
MIB_IF_ROW2.receive_link_speed equ 1200
MIB_IF_ROW2.in_octets equ 1208
MIB_IF_ROW2.in_ucast_pkts equ 1216
MIB_IF_ROW2.in_n_ucast_pkts equ 1224
MIB_IF_ROW2.in_discards equ 1232
MIB_IF_ROW2.in_errors equ 1240
MIB_IF_ROW2.in_unknown_protos equ 1248
MIB_IF_ROW2.in_ucast_octets equ 1256
MIB_IF_ROW2.in_multicast_octets equ 1264
MIB_IF_ROW2.in_broadcast_octets equ 1272
MIB_IF_ROW2.out_octets equ 1280
MIB_IF_ROW2.out_ucast_pkts equ 1288
MIB_IF_ROW2.out_n_ucast_pkts equ 1296
MIB_IF_ROW2.out_discards equ 1304
MIB_IF_ROW2.out_errors equ 1312
MIB_IF_ROW2.out_ucast_octets equ 1320
MIB_IF_ROW2.out_multicast_octets equ 1328
MIB_IF_ROW2.out_broadcast_octets equ 1336
MIB_IF_ROW2.out_q_len equ 1344
NET_LUID_LH_size equ 8
NET_LUID_LH.raw equ 0
NET_LUID_LH_0_size equ 8
NET_LUID_LH_0._bitfield equ 0
MIB_IF_ROW2_0_size equ 1
MIB_IF_ROW2_0._bitfield equ 0
MONITORINFO_size equ 40
MONITORINFO.cb_size equ 0
MONITORINFO.rc_monitor equ 4
MONITORINFO.rc_work equ 20
MONITORINFO.dw_flags equ 36
MONITORINFOEXW_size equ 104
MONITORINFOEXW.monitor_info equ 0
MONITORINFOEXW.sz_device equ 40
MSG_size equ 48
MSG.hwnd equ 0
MSG.message equ 8
MSG.w_param equ 16
MSG.l_param equ 24
MSG.time equ 32
MSG.pt equ 36
PROCESSENTRY32W_size equ 568
PROCESSENTRY32W.dw_size equ 0
PROCESSENTRY32W.cnt_usage equ 4
PROCESSENTRY32W.th32_process_id equ 8
PROCESSENTRY32W.th32_default_heap_id equ 16
PROCESSENTRY32W.th32_module_id equ 24
PROCESSENTRY32W.cnt_threads equ 28
PROCESSENTRY32W.th32_parent_process_id equ 32
PROCESSENTRY32W.pc_pri_class_base equ 36
PROCESSENTRY32W.dw_flags equ 40
PROCESSENTRY32W.sz_exe_file equ 44
PROCESS_MEMORY_COUNTERS_EX_size equ 80
PROCESS_MEMORY_COUNTERS_EX.cb equ 0
PROCESS_MEMORY_COUNTERS_EX.page_fault_count equ 4
PROCESS_MEMORY_COUNTERS_EX.peak_working_set_size equ 8
PROCESS_MEMORY_COUNTERS_EX.working_set_size equ 16
PROCESS_MEMORY_COUNTERS_EX.quota_peak_paged_pool_usage equ 24
PROCESS_MEMORY_COUNTERS_EX.quota_paged_pool_usage equ 32
PROCESS_MEMORY_COUNTERS_EX.quota_peak_non_paged_pool_usage equ 40
PROCESS_MEMORY_COUNTERS_EX.quota_non_paged_pool_usage equ 48
PROCESS_MEMORY_COUNTERS_EX.pagefile_usage equ 56
PROCESS_MEMORY_COUNTERS_EX.peak_pagefile_usage equ 64
PROCESS_MEMORY_COUNTERS_EX.private_usage equ 72
BITMAPINFO_size equ 44
BITMAPINFO.bmi_header equ 0
BITMAPINFO.bmi_colors equ 40
RGBQUAD_size equ 4
RGBQUAD.rgb_blue equ 0
RGBQUAD.rgb_green equ 1
RGBQUAD.rgb_red equ 2
RGBQUAD.rgb_reserved equ 3
PHYSICAL_MONITOR_size equ 264
PHYSICAL_MONITOR.h_physical_monitor equ 0
PHYSICAL_MONITOR.sz_physical_monitor_description equ 8
STARTUPINFOW_size equ 104
STARTUPINFOW.cb equ 0
STARTUPINFOW.lp_reserved equ 8
STARTUPINFOW.lp_desktop equ 16
STARTUPINFOW.lp_title equ 24
STARTUPINFOW.dw_x equ 32
STARTUPINFOW.dw_y equ 36
STARTUPINFOW.dw_x_size equ 40
STARTUPINFOW.dw_y_size equ 44
STARTUPINFOW.dw_x_count_chars equ 48
STARTUPINFOW.dw_y_count_chars equ 52
STARTUPINFOW.dw_fill_attribute equ 56
STARTUPINFOW.dw_flags equ 60
STARTUPINFOW.w_show_window equ 64
STARTUPINFOW.cb_reserved2 equ 66
STARTUPINFOW.lp_reserved2 equ 72
STARTUPINFOW.h_std_input equ 80
STARTUPINFOW.h_std_output equ 88
STARTUPINFOW.h_std_error equ 96
TRACKMOUSEEVENT_size equ 24
TRACKMOUSEEVENT.cb_size equ 0
TRACKMOUSEEVENT.dw_flags equ 4
TRACKMOUSEEVENT.hwnd_track equ 8
TRACKMOUSEEVENT.dw_hover_time equ 16
URL_COMPONENTS_size equ 104
URL_COMPONENTS.dw_struct_size equ 0
URL_COMPONENTS.lpsz_scheme equ 8
URL_COMPONENTS.dw_scheme_length equ 16
URL_COMPONENTS.n_scheme equ 20
URL_COMPONENTS.lpsz_host_name equ 24
URL_COMPONENTS.dw_host_name_length equ 32
URL_COMPONENTS.n_port equ 36
URL_COMPONENTS.lpsz_user_name equ 40
URL_COMPONENTS.dw_user_name_length equ 48
URL_COMPONENTS.lpsz_password equ 56
URL_COMPONENTS.dw_password_length equ 64
URL_COMPONENTS.lpsz_url_path equ 72
URL_COMPONENTS.dw_url_path_length equ 80
URL_COMPONENTS.lpsz_extra_info equ 88
URL_COMPONENTS.dw_extra_info_length equ 96
WINDOWPLACEMENT_size equ 44
WINDOWPLACEMENT.length equ 0
WINDOWPLACEMENT.flags equ 4
WINDOWPLACEMENT.show_cmd equ 8
WINDOWPLACEMENT.pt_min_position equ 12
WINDOWPLACEMENT.pt_max_position equ 20
WINDOWPLACEMENT.rc_normal_position equ 28
WLAN_AVAILABLE_NETWORK_size equ 628
WLAN_AVAILABLE_NETWORK.str_profile_name equ 0
WLAN_AVAILABLE_NETWORK.dot11_ssid equ 512
WLAN_AVAILABLE_NETWORK.dot11_bss_type equ 548
WLAN_AVAILABLE_NETWORK.u_number_of_bssids equ 552
WLAN_AVAILABLE_NETWORK.b_network_connectable equ 556
WLAN_AVAILABLE_NETWORK.wlan_not_connectable_reason equ 560
WLAN_AVAILABLE_NETWORK.u_number_of_phy_types equ 564
WLAN_AVAILABLE_NETWORK.dot11_phy_types equ 568
WLAN_AVAILABLE_NETWORK.b_more_phy_types equ 600
WLAN_AVAILABLE_NETWORK.wlan_signal_quality equ 604
WLAN_AVAILABLE_NETWORK.b_security_enabled equ 608
WLAN_AVAILABLE_NETWORK.dot11_default_auth_algorithm equ 612
WLAN_AVAILABLE_NETWORK.dot11_default_cipher_algorithm equ 616
WLAN_AVAILABLE_NETWORK.dw_flags equ 620
WLAN_AVAILABLE_NETWORK.dw_reserved equ 624
DOT11_SSID_size equ 36
DOT11_SSID.u_ssid_length equ 0
DOT11_SSID.uc_ssid equ 4
SYSTEMTIME_size equ 16
SYSTEMTIME.w_year equ 0
SYSTEMTIME.w_month equ 2
SYSTEMTIME.w_day_of_week equ 4
SYSTEMTIME.w_day equ 6
SYSTEMTIME.w_hour equ 8
SYSTEMTIME.w_minute equ 10
SYSTEMTIME.w_second equ 12
SYSTEMTIME.w_milliseconds equ 14
SYSTEM_POWER_STATUS_size equ 12
SYSTEM_POWER_STATUS.ac_line_status equ 0
SYSTEM_POWER_STATUS.battery_flag equ 1
SYSTEM_POWER_STATUS.battery_life_percent equ 2
SYSTEM_POWER_STATUS.system_status_flag equ 3
SYSTEM_POWER_STATUS.battery_life_time equ 4
SYSTEM_POWER_STATUS.battery_full_life_time equ 8
TOKEN_PRIVILEGES_size equ 16
TOKEN_PRIVILEGES.privilege_count equ 0
TOKEN_PRIVILEGES.privileges equ 4
WLAN_CONNECTION_PARAMETERS_size equ 40
WLAN_CONNECTION_PARAMETERS.wlan_connection_mode equ 0
WLAN_CONNECTION_PARAMETERS.str_profile equ 8
WLAN_CONNECTION_PARAMETERS.p_dot11_ssid equ 16
WLAN_CONNECTION_PARAMETERS.p_desired_bssid_list equ 24
WLAN_CONNECTION_PARAMETERS.dot11_bss_type equ 32
WLAN_CONNECTION_PARAMETERS.dw_flags equ 36
WNDCLASSW_size equ 72
WNDCLASSW.style equ 0
WNDCLASSW.lpfn_wnd_proc equ 8
WNDCLASSW.cb_cls_extra equ 16
WNDCLASSW.cb_wnd_extra equ 20
WNDCLASSW.h_instance equ 24
WNDCLASSW.h_icon equ 32
WNDCLASSW.h_cursor equ 40
WNDCLASSW.hbr_background equ 48
WNDCLASSW.lpsz_menu_name equ 56
WNDCLASSW.lpsz_class_name equ 64
D2D1_MAPPED_RECT_size equ 16
D2D1_MAPPED_RECT.pitch equ 0
D2D1_MAPPED_RECT.bits equ 8
DWRITE_INLINE_OBJECT_METRICS_size equ 16
DWRITE_INLINE_OBJECT_METRICS.width equ 0
DWRITE_INLINE_OBJECT_METRICS.height equ 4
DWRITE_INLINE_OBJECT_METRICS.baseline equ 8
DWRITE_INLINE_OBJECT_METRICS.supports_sideways equ 12
STATSTG_size equ 80
STATSTG.pwcs_name equ 0
STATSTG.type_ equ 8
STATSTG.cb_size equ 16
STATSTG.mtime equ 24
STATSTG.ctime equ 32
STATSTG.atime equ 40
STATSTG.grf_mode equ 48
STATSTG.grf_locks_supported equ 52
STATSTG.clsid equ 56
STATSTG.grf_state_bits equ 72
STATSTG.reserved equ 76
IAdaptiveNotificationText_size equ 8
IAdaptiveNotificationText.p equ 0
IApplicationActivationManager_size equ 8
IApplicationActivationManager.p equ 0
IAudioCaptureClient_size equ 8
IAudioCaptureClient.p equ 0
IAudioClient_size equ 8
IAudioClient.p equ 0
IAudioEndpointVolume_size equ 8
IAudioEndpointVolume.p equ 0
IAudioSessionControl2_size equ 8
IAudioSessionControl2.p equ 0
IAudioSessionManager2_size equ 8
IAudioSessionManager2.p equ 0
IBluetoothDeviceStatics2_size equ 8
IBluetoothDeviceStatics2.p equ 0
IBluetoothLEDeviceStatics2_size equ 8
IBluetoothLEDeviceStatics2.p equ 0
ICompositionAnimation_size equ 8
ICompositionAnimation.p equ 0
ICompositionDrawingSurfaceInterop_size equ 8
ICompositionDrawingSurfaceInterop.p equ 0
ICompositionEffectSourceParameterFactory_size equ 8
ICompositionEffectSourceParameterFactory.p equ 0
ICompositionGradientBrush_size equ 8
ICompositionGradientBrush.p equ 0
ICompositionGradientBrush2_size equ 8
ICompositionGradientBrush2.p equ 0
ICompositionGraphicsDevice_size equ 8
ICompositionGraphicsDevice.p equ 0
ICompositionGraphicsDeviceInterop_size equ 8
ICompositionGraphicsDeviceInterop.p equ 0
ICompositionNineGridBrush_size equ 8
ICompositionNineGridBrush.p equ 0
ICompositionObject_size equ 8
ICompositionObject.p equ 0
ICompositionPropertySet_size equ 8
ICompositionPropertySet.p equ 0
ICompositionRoundedRectangleGeometry_size equ 8
ICompositionRoundedRectangleGeometry.p equ 0
ICompositionSpriteShape_size equ 8
ICompositionSpriteShape.p equ 0
ICompositionSurface_size equ 8
ICompositionSurface.p equ 0
ICompositionSurfaceBrush_size equ 8
ICompositionSurfaceBrush.p equ 0
ICompositionTarget_size equ 8
ICompositionTarget.p equ 0
ICompositor_size equ 8
ICompositor.p equ 0
ICompositor2_size equ 8
ICompositor2.p equ 0
ICompositor3_size equ 8
ICompositor3.p equ 0
ICompositor4_size equ 8
ICompositor4.p equ 0
ICompositor5_size equ 8
ICompositor5.p equ 0
ICompositor6_size equ 8
ICompositor6.p equ 0
ICompositorDesktopInterop_size equ 8
ICompositorDesktopInterop.p equ 0
ICompositorInterop_size equ 8
ICompositorInterop.p equ 0
ICompositorWithRadialGradient_size equ 8
ICompositorWithRadialGradient.p equ 0
IConnectionProfile_size equ 8
IConnectionProfile.p equ 0
IConnectionProfile2_size equ 8
IConnectionProfile2.p equ 0
IContainerVisual_size equ 8
IContainerVisual.p equ 0
ID2D1Device_size equ 8
ID2D1Device.p equ 0
ID2D1DeviceContext_size equ 8
ID2D1DeviceContext.p equ 0
ID2D1Factory_size equ 8
ID2D1Factory.p equ 0
ID2D1Factory1_size equ 8
ID2D1Factory1.p equ 0
ID2D1GeometrySink_size equ 8
ID2D1GeometrySink.p equ 0
ID2D1RenderTarget_size equ 8
ID2D1RenderTarget.p equ 0
ID2D1StrokeStyle_size equ 8
ID2D1StrokeStyle.p equ 0
ID3D11Device_size equ 8
ID3D11Device.p equ 0
IDCompositionDesktopDevice_size equ 8
IDCompositionDesktopDevice.p equ 0
IDCompositionTarget_size equ 8
IDCompositionTarget.p equ 0
IDCompositionVisual2_size equ 8
IDCompositionVisual2.p equ 0
IDWriteFactory_size equ 8
IDWriteFactory.p equ 0
IDWriteFontCollection_size equ 8
IDWriteFontCollection.p equ 0
IDWriteTextFormat_size equ 8
IDWriteTextFormat.p equ 0
IDWriteTextLayout_size equ 8
IDWriteTextLayout.p equ 0
IDWriteTypography_size equ 8
IDWriteTypography.p equ 0
IDXGIDevice_size equ 8
IDXGIDevice.p equ 0
IDXGIDevice3_size equ 8
IDXGIDevice3.p equ 0
IDataObject_size equ 8
IDataObject.p equ 0
IDataReaderFactory_size equ 8
IDataReaderFactory.p equ 0
IDataWriterFactory_size equ 8
IDataWriterFactory.p equ 0
IDeploymentResult_size equ 8
IDeploymentResult.p equ 0
IDesktopWallpaper_size equ 8
IDesktopWallpaper.p equ 0
IDeviceInformation_size equ 8
IDeviceInformation.p equ 0
IDeviceInformationStatics_size equ 8
IDeviceInformationStatics.p equ 0
IDeviceInformationStatics2_size equ 8
IDeviceInformationStatics2.p equ 0
IDropTarget_size equ 8
IDropTarget.p equ 0
IDropTargetHelper_size equ 8
IDropTargetHelper.p equ 0
IEnumShellItems_size equ 8
IEnumShellItems.p equ 0
IExtractIconW_size equ 8
IExtractIconW.p equ 0
IFileOpenDialog_size equ 8
IFileOpenDialog.p equ 0
IGlobalSystemMediaTransportControlsSession_size equ 8
IGlobalSystemMediaTransportControlsSession.p equ 0
IGlobalSystemMediaTransportControlsSessionManager_size equ 8
IGlobalSystemMediaTransportControlsSessionManager.p equ 0
IGlobalSystemMediaTransportControlsSessionManagerStatics_size equ 8
IGlobalSystemMediaTransportControlsSessionManagerStatics.p equ 0
IGlobalSystemMediaTransportControlsSessionMediaProperties_size equ 8
IGlobalSystemMediaTransportControlsSessionMediaProperties.p equ 0
IInvokeProvider_size equ 8
IInvokeProvider.p equ 0
IKeyFrameAnimation_size equ 8
IKeyFrameAnimation.p equ 0
IKeyFrameAnimation3_size equ 8
IKeyFrameAnimation3.p equ 0
IMMDevice_size equ 8
IMMDevice.p equ 0
IMMDeviceEnumerator_size equ 8
IMMDeviceEnumerator.p equ 0
INaturalMotionAnimation_size equ 8
INaturalMotionAnimation.p equ 0
INetworkInformationStatics_size equ 8
INetworkInformationStatics.p equ 0
INotificationBinding_size equ 8
INotificationBinding.p equ 0
IPackageManager_size equ 8
IPackageManager.p equ 0
IPersistFile_size equ 8
IPersistFile.p equ 0
IPropertyStore_size equ 8
IPropertyStore.p equ 0
IPropertyValueStatics_size equ 8
IPropertyValueStatics.p equ 0
IQueryOptions_size equ 8
IQueryOptions.p equ 0
IRadio_size equ 8
IRadio.p equ 0
IRadioStatics_size equ 8
IRadioStatics.p equ 0
IRandomAccessStream_size equ 8
IRandomAccessStream.p equ 0
IRandomAccessStreamReference_size equ 8
IRandomAccessStreamReference.p equ 0
IRandomAccessStreamReferenceStatics_size equ 8
IRandomAccessStreamReferenceStatics.p equ 0
IRangeValueProvider_size equ 8
IRangeValueProvider.p equ 0
IRawElementProviderFragment_size equ 8
IRawElementProviderFragment.p equ 0
IRawElementProviderFragmentRoot_size equ 8
IRawElementProviderFragmentRoot.p equ 0
IRawElementProviderSimple_size equ 8
IRawElementProviderSimple.p equ 0
IScalarNaturalMotionAnimation_size equ 8
IScalarNaturalMotionAnimation.p equ 0
ISelectionItemProvider_size equ 8
ISelectionItemProvider.p equ 0
IShapeVisual_size equ 8
IShapeVisual.p equ 0
IShellItem_size equ 8
IShellItem.p equ 0
IShellItem2_size equ 8
IShellItem2.p equ 0
IShellItemArray_size equ 8
IShellItemArray.p equ 0
IShellItemImageFactory_size equ 8
IShellItemImageFactory.p equ 0
IShellLinkW_size equ 8
IShellLinkW.p equ 0
ISimpleAudioVolume_size equ 8
ISimpleAudioVolume.p equ 0
ISpriteVisual_size equ 8
ISpriteVisual.p equ 0
ISpriteVisual2_size equ 8
ISpriteVisual2.p equ 0
IStorageFolderQueryOperations_size equ 8
IStorageFolderQueryOperations.p equ 0
IStorageFolderStatics_size equ 8
IStorageFolderStatics.p equ 0
IStorageItem_size equ 8
IStorageItem.p equ 0
IToggleProvider_size equ 8
IToggleProvider.p equ 0
IUIAutomation_size equ 8
IUIAutomation.p equ 0
IUIAutomationElement_size equ 8
IUIAutomationElement.p equ 0
IUIAutomationInvokePattern_size equ 8
IUIAutomationInvokePattern.p equ 0
IUserNotification_size equ 8
IUserNotification.p equ 0
IUserNotificationListener_size equ 8
IUserNotificationListener.p equ 0
IUserNotificationListenerStatics_size equ 8
IUserNotificationListenerStatics.p equ 0
IValueProvider_size equ 8
IValueProvider.p equ 0
IVisual_size equ 8
IVisual.p equ 0
IVisualCollection_size equ 8
IVisualCollection.p equ 0
IWICBitmapFrameEncode_size equ 8
IWICBitmapFrameEncode.p equ 0
IWICBitmapSource_size equ 8
IWICBitmapSource.p equ 0
IWICImagingFactory_size equ 8
IWICImagingFactory.p equ 0
IAudioSessionEnumerator_size equ 8
IAudioSessionEnumerator.p equ 0
ICompositionEffectSourceParameter_size equ 8
ICompositionEffectSourceParameter.p equ 0
ICompositionColorGradientStopCollection_size equ 8
ICompositionColorGradientStopCollection.p equ 0
ICompositionDrawingSurface_size equ 8
ICompositionDrawingSurface.p equ 0
ICompositionColorBrush_size equ 8
ICompositionColorBrush.p equ 0
ICubicBezierEasingFunction_size equ 8
ICubicBezierEasingFunction.p equ 0
ICompositionEffectFactory_size equ 8
ICompositionEffectFactory.p equ 0
IExpressionAnimation_size equ 8
IExpressionAnimation.p equ 0
IInsetClip_size equ 8
IInsetClip.p equ 0
ILinearEasingFunction_size equ 8
ILinearEasingFunction.p equ 0
IScalarKeyFrameAnimation_size equ 8
IScalarKeyFrameAnimation.p equ 0
ICompositionBackdropBrush_size equ 8
ICompositionBackdropBrush.p equ 0
IDropShadow_size equ 8
IDropShadow.p equ 0
ICompositionMaskBrush_size equ 8
ICompositionMaskBrush.p equ 0
IStepEasingFunction_size equ 8
IStepEasingFunction.p equ 0
ICompositionColorGradientStop_size equ 8
ICompositionColorGradientStop.p equ 0
ICompositionLinearGradientBrush_size equ 8
ICompositionLinearGradientBrush.p equ 0
ISpringScalarNaturalMotionAnimation_size equ 8
ISpringScalarNaturalMotionAnimation.p equ 0
ICompositionPathGeometry_size equ 8
ICompositionPathGeometry.p equ 0
ICompositionGeometricClip_size equ 8
ICompositionGeometricClip.p equ 0
IDesktopWindowTarget_size equ 8
IDesktopWindowTarget.p equ 0
ICompositionRadialGradientBrush_size equ 8
ICompositionRadialGradientBrush.p equ 0
ID2D1Bitmap1_size equ 8
ID2D1Bitmap1.p equ 0
ID2D1BitmapBrush1_size equ 8
ID2D1BitmapBrush1.p equ 0
ID2D1SolidColorBrush_size equ 8
ID2D1SolidColorBrush.p equ 0
ID2D1GradientStopCollection1_size equ 8
ID2D1GradientStopCollection1.p equ 0
ID2D1LinearGradientBrush_size equ 8
ID2D1LinearGradientBrush.p equ 0
ID2D1RadialGradientBrush_size equ 8
ID2D1RadialGradientBrush.p equ 0
ID2D1RoundedRectangleGeometry_size equ 8
ID2D1RoundedRectangleGeometry.p equ 0
ID2D1PathGeometry_size equ 8
ID2D1PathGeometry.p equ 0
ID2D1PathGeometry1_size equ 8
ID2D1PathGeometry1.p equ 0
ID2D1StrokeStyle1_size equ 8
ID2D1StrokeStyle1.p equ 0
ID2D1Bitmap_size equ 8
ID2D1Bitmap.p equ 0
ID2D1BitmapBrush_size equ 8
ID2D1BitmapBrush.p equ 0
ID2D1GradientStopCollection_size equ 8
ID2D1GradientStopCollection.p equ 0
IDCompositionRectangleClip_size equ 8
IDCompositionRectangleClip.p equ 0
IDWriteInlineObject_size equ 8
IDWriteInlineObject.p equ 0
IDataReader_size equ 8
IDataReader.p equ 0
IDataWriter_size equ 8
IDataWriter.p equ 0
IGlobalSystemMediaTransportControlsSessionTimelineProperties_size equ 8
IGlobalSystemMediaTransportControlsSessionTimelineProperties.p equ 0
IGlobalSystemMediaTransportControlsSessionPlaybackInfo_size equ 8
IGlobalSystemMediaTransportControlsSessionPlaybackInfo.p equ 0
IAudioEndpointVolumeCallback_size equ 8
IAudioEndpointVolumeCallback.p equ 0
ICompositionBrush_size equ 8
ICompositionBrush.p equ 0
ICompositionClip_size equ 8
ICompositionClip.p equ 0
ICompositionEasingFunction_size equ 8
ICompositionEasingFunction.p equ 0
ICompositionGeometry_size equ 8
ICompositionGeometry.p equ 0
ICompositionShadow_size equ 8
ICompositionShadow.p equ 0
ICompositionShape_size equ 8
ICompositionShape.p equ 0
IDropSource_size equ 8
IDropSource.p equ 0
IGraphicsEffect_size equ 8
IGraphicsEffect.p equ 0
IGraphicsEffectD2D1Interop_size equ 8
IGraphicsEffectD2D1Interop.p equ 0
IGraphicsEffectSource_size equ 8
IGraphicsEffectSource.p equ 0
IMMNotificationClient_size equ 8
IMMNotificationClient.p equ 0
IPropertyValue_size equ 8
IPropertyValue.p equ 0
NetworkStatusChangedEventHandler_size equ 8
NetworkStatusChangedEventHandler.p equ 0
IMMDeviceCollection_size equ 8
IMMDeviceCollection.p equ 0
IInputStream_size equ 8
IInputStream.p equ 0
IOutputStream_size equ 8
IOutputStream.p equ 0
IStorageItemQueryResult_size equ 8
IStorageItemQueryResult.p equ 0
IUIAutomationTreeWalker_size equ 8
IUIAutomationTreeWalker.p equ 0
INotification_size equ 8
INotification.p equ 0
IAppInfo_size equ 8
IAppInfo.p equ 0
IWICBitmapDecoder_size equ 8
IWICBitmapDecoder.p equ 0
IWICBitmapEncoder_size equ 8
IWICBitmapEncoder.p equ 0
IWICFormatConverter_size equ 8
IWICFormatConverter.p equ 0
IWICBitmapScaler_size equ 8
IWICBitmapScaler.p equ 0
IWICStream_size equ 8
IWICStream.p equ 0
IWICBitmap_size equ 8
IWICBitmap.p equ 0
IAudioSessionControl_size equ 8
IAudioSessionControl.p equ 0
ICompositionEffectBrush_size equ 8
ICompositionEffectBrush.p equ 0
ICompositionPath_size equ 8
ICompositionPath.p equ 0
IGlobalSystemMediaTransportControlsSessionPlaybackControls_size equ 8
IGlobalSystemMediaTransportControlsSessionPlaybackControls.p equ 0
INotificationVisual_size equ 8
INotificationVisual.p equ 0
IAppDisplayInfo_size equ 8
IAppDisplayInfo.p equ 0
IWICBitmapFrameDecode_size equ 8
IWICBitmapFrameDecode.p equ 0
IWICBitmapLock_size equ 8
IWICBitmapLock.p equ 0
ABE_BOTTOM equ 3
ABE_TOP equ 1
ABM_GETSTATE equ 4
ABM_NEW equ 0
ABM_REMOVE equ 1
ABM_SETPOS equ 3
ABM_SETSTATE equ 10
ABS_ALWAYSONTOP equ 2
ABS_AUTOHIDE equ 1
ACCESS_SCHEME equ 16
ASFW_ANY equ 4294967295
ATTACH_PARENT_PROCESS equ 4294967295
AUDCLNT_BUFFERFLAGS_SILENT equ 2
AUDCLNT_SHAREMODE_SHARED equ 0
AUDCLNT_STREAMFLAGS_LOOPBACK equ 131072
AnimationDelayBehavior_SetInitialValueBeforeDelay equ 1
AnimationIterationBehavior_Forever equ 1
AudioSessionStateActive equ 1
AudioSessionStateExpired equ 2
AudioSessionStateInactive equ 0
BI_BITFIELDS equ 3
CBM_INIT equ 4
CFS_EXCLUDE equ 128
CFS_POINT equ 2
CF_DIB equ 8
CF_HDROP equ 15
CF_UNICODETEXT equ 13
CLSCTX_ALL equ 23
CLSCTX_INPROC_SERVER equ 1
COINIT_APARTMENTTHREADED equ 2
COINIT_MULTITHREADED equ 0
CREATE_ALWAYS equ 2
CS_DBLCLKS equ 8
CompositionMappingMode_Absolute equ 0
CompositionStretch_Fill equ 1
CompositionStretch_None equ 0
D2D1_ALPHA_MODE_PREMULTIPLIED equ 1
D2D1_ANTIALIAS_MODE_PER_PRIMITIVE equ 0
D2D1_ARC_SIZE_LARGE equ 1
D2D1_ARC_SIZE_SMALL equ 0
D2D1_BITMAP_OPTIONS_CANNOT_DRAW equ 2
D2D1_BITMAP_OPTIONS_CPU_READ equ 4
D2D1_BITMAP_OPTIONS_TARGET equ 1
D2D1_CAP_STYLE_ROUND equ 2
D2D1_DEVICE_CONTEXT_OPTIONS_NONE equ 0
D2D1_DRAW_TEXT_OPTIONS_CLIP equ 2
D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT equ 4
D2D1_DRAW_TEXT_OPTIONS_NONE equ 0
D2D1_EXTEND_MODE_CLAMP equ 0
D2D1_FACTORY_TYPE_SINGLE_THREADED equ 0
D2D1_FIGURE_BEGIN_FILLED equ 0
D2D1_FIGURE_BEGIN_HOLLOW equ 1
D2D1_FIGURE_END_CLOSED equ 1
D2D1_FIGURE_END_OPEN equ 0
D2D1_GAMMA_2_2 equ 0
D2D1_INTERPOLATION_MODE_HIGH_QUALITY_CUBIC equ 5
D2D1_INTERPOLATION_MODE_NEAREST_NEIGHBOR equ 0
D2D1_LINE_JOIN_ROUND equ 2
D2D1_MAP_OPTIONS_READ equ 1
D2D1_SWEEP_DIRECTION_CLOCKWISE equ 1
D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE equ 2
D3D11_CREATE_DEVICE_BGRA_SUPPORT equ 32
D3D11_SDK_VERSION equ 7
D3D_DRIVER_TYPE_HARDWARE equ 1
D3D_DRIVER_TYPE_WARP equ 5
DEVICE_STATE_ACTIVE equ 1
DIB_RGB_COLORS equ 0
DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 equ 0xfffffffffffffffc
DVASPECT_CONTENT equ 1
DWMWA_CLOAKED equ 14
DWMWA_EXCLUDED_FROM_PEEK equ 12
DWMWA_EXTENDED_FRAME_BOUNDS equ 9
DWMWA_USE_HOSTBACKDROPBRUSH equ 17
DWM_TNP_OPACITY equ 4
DWM_TNP_RECTDESTINATION equ 1
DWM_TNP_RECTSOURCE equ 2
DWM_TNP_VISIBLE equ 8
DWRITE_FACTORY_TYPE_SHARED equ 0
DWRITE_FONT_FEATURE_TAG_TABULAR_FIGURES equ 1836412532
DWRITE_FONT_STRETCH_NORMAL equ 5
DWRITE_FONT_STYLE_NORMAL equ 0
DWRITE_MEASURING_MODE_NATURAL equ 0
DWRITE_PARAGRAPH_ALIGNMENT_CENTER equ 2
DWRITE_PARAGRAPH_ALIGNMENT_NEAR equ 0
DWRITE_TEXT_ALIGNMENT_CENTER equ 2
DWRITE_TEXT_ALIGNMENT_LEADING equ 0
DWRITE_TEXT_ALIGNMENT_TRAILING equ 1
DWRITE_TRIMMING_GRANULARITY_CHARACTER equ 1
DWRITE_WORD_WRAPPING_NO_WRAP equ 1
DWRITE_WORD_WRAPPING_WRAP equ 0
DXGI_FORMAT_B8G8R8A8_UNORM equ 87
DeviceInformationKind_Device equ 3
DirectXAlphaMode_Premultiplied equ 1
DirectXPixelFormat_B8G8R8A8UIntNormalized equ 87
ERROR_ACCESS_DENIED equ 5
ERROR_ALREADY_EXISTS equ 183
EVENT_OBJECT_CLOAKED equ 32791
EVENT_OBJECT_LOCATIONCHANGE equ 32779
EVENT_OBJECT_SHOW equ 32770
EVENT_OBJECT_UNCLOAKED equ 32792
EVENT_SYSTEM_FOREGROUND equ 3
EVENT_SYSTEM_MINIMIZEEND equ 23
EVENT_SYSTEM_MINIMIZESTART equ 22
EVENT_SYSTEM_MOVESIZEEND equ 11
EWX_HYBRID_SHUTDOWN equ 4194304
EWX_LOGOFF equ 0
EWX_POWEROFF equ 8
EWX_REBOOT equ 2
EWX_RESTARTAPPS equ 64
FILE_APPEND_DATA equ 4
FILE_SHARE_DELETE equ 4
FILE_SHARE_READ equ 1
FILE_SHARE_WRITE equ 2
FORMAT_MESSAGE_FROM_SYSTEM equ 4096
FORMAT_MESSAGE_IGNORE_INSERTS equ 512
FolderDepth_Deep equ 1
GA_ROOT equ 2
GA_ROOTOWNER equ 3
GENERIC_READ equ 2147483648
GENERIC_WRITE equ 1073741824
GIL_FORSHELL equ 2
GIL_NOTFILENAME equ 8
GMEM_MOVEABLE equ 2
GWL_EXSTYLE equ -20
GWL_STYLE equ -16
GW_OWNER equ 4
GlobalSystemMediaTransportControlsSessionPlaybackStatus_Playing equ 4
HC_ACTION equ 0
HKEY_CURRENT_USER equ 0xffffffff80000001
HKEY_LOCAL_MACHINE equ 0xffffffff80000002
HWND_BROADCAST equ 65535
HWND_TOPMOST equ 0xffffffffffffffff
HeapOptimizeResources equ 3
IDYES equ 6
INPUT_KEYBOARD equ 1
INVALID_HANDLE_VALUE equ 0xffffffffffffffff
IndexerOption_OnlyUseIndexer equ 1
KEYEVENTF_KEYUP equ 2
KEY_NOTIFY equ 16
KEY_READ equ 131097
KF_FLAG_DEFAULT equ 0
LOAD_LIBRARY_SEARCH_SYSTEM32 equ 2048
LWA_ALPHA equ 2
MAPVK_VK_TO_CHAR equ 2
MB_DEFBUTTON2 equ 256
MB_ICONASTERISK equ 64
MB_ICONERROR equ 16
MB_ICONINFORMATION equ 64
MB_ICONQUESTION equ 32
MB_OK equ 0
MB_SETFOREGROUND equ 65536
MB_YESNO equ 4
MDT_EFFECTIVE_DPI equ 0
MONITOR_DEFAULTTONEAREST equ 2
MONITOR_DEFAULTTONULL equ 0
MSGFLT_ALLOW equ 1
NIF_GUID equ 32
NIF_ICON equ 2
NIF_INFO equ 16
NIF_MESSAGE equ 1
NIF_STATE equ 8
NIF_TIP equ 4
NIN_SELECT equ 1024
NIS_HIDDEN equ 1
NOTIFY_FOR_THIS_SESSION equ 0
NameDisplay equ 3
NavigateDirection_FirstChild equ 3
NavigateDirection_LastChild equ 4
NavigateDirection_NextSibling equ 1
NavigateDirection_Parent equ 0
NavigateDirection_PreviousSibling equ 2
NetworkConnectivityLevel_InternetAccess equ 3
NotificationKind_Other equ 4
NotificationKinds_Toast equ 1
NotificationProcessing_ImportantMostRecent equ 1
OBJID_WINDOW equ 0
OPEN_EXISTING equ 3
PM_REMOVE equ 1
PROCESS_NAME_WIN32 equ 0
PROCESS_QUERY_LIMITED_INFORMATION equ 4096
PROCESS_SYNCHRONIZE equ 1048576
PROCESS_TERMINATE equ 1
PackageOrigin_Inbox equ 2
ProviderOptions_ServerSideProvider equ 2
ProviderOptions_UseComThreading equ 32
QUNS_RUNNING_D3D_FULL_SCREEN equ 3
REG_DWORD equ 4
REG_NOTIFY_CHANGE_LAST_SET equ 4
REG_NOTIFY_CHANGE_NAME equ 1
REG_SZ equ 1
RGN_OR equ 2
RO_INIT_SINGLETHREADED equ 0
RRF_RT_ANY equ 65535
RRF_RT_REG_DWORD equ 16
RadioKind_Bluetooth equ 3
RadioKind_WiFi equ 1
RadioState_Off equ 2
RadioState_On equ 1
SC_CLOSE equ 61536
SE_PRIVILEGE_ENABLED equ 2
SHTDN_REASON_FLAG_PLANNED equ 2147483648
SIGDN_FILESYSPATH equ -2147123200
SIGDN_NORMALDISPLAY equ 0
SIGDN_PARENTRELATIVEPARSING equ -2147385343
SIIGBF_ICONONLY equ 4
SIIGBF_RESIZETOFIT equ 0
SIZEOF_APPBARDATA equ 48
SIZEOF_BITMAP equ 32
SIZEOF_BITMAPINFO equ 44
SIZEOF_BITMAPINFOHEADER equ 40
SIZEOF_FORMATETC equ 32
SIZEOF_INPUT equ 40
SIZEOF_KBDLLHOOKSTRUCT equ 24
SIZEOF_LASTINPUTINFO equ 8
SIZEOF_MEMORYSTATUSEX equ 64
SIZEOF_MONITORINFO equ 40
SIZEOF_MONITORINFOEXW equ 104
SIZEOF_PHYSICAL_MONITOR equ 264
SIZEOF_PROCESSENTRY32W equ 568
SIZEOF_PROCESS_MEMORY_COUNTERS_EX equ 80
SIZEOF_STARTUPINFOW equ 104
SIZEOF_TRACKMOUSEEVENT equ 24
SIZEOF_URL_COMPONENTS equ 104
SIZEOF_WINDOWPLACEMENT equ 44
SIZEOF_WLAN_AVAILABLE_NETWORK equ 628
SMTO_ABORTIFHUNG equ 2
SMTO_NOTIMEOUTIFNOTHUNG equ 8
SM_SWAPBUTTON equ 23
SPI_GETCLIENTAREAANIMATION equ 4162
SPI_GETWHEELSCROLLLINES equ 104
STD_ERROR_HANDLE equ 4294967284
STGM_READ equ 0
SWP_ASYNCWINDOWPOS equ 16384
SWP_NOACTIVATE equ 16
SWP_NOMOVE equ 2
SWP_NOOWNERZORDER equ 512
SWP_NOSIZE equ 1
SWP_NOZORDER equ 4
SW_HIDE equ 0
SW_MAXIMIZE equ 3
SW_MINIMIZE equ 6
SW_RESTORE equ 9
SW_SHOWNA equ 8
SW_SHOWNOACTIVATE equ 4
SW_SHOWNORMAL equ 1
SYNCHRONIZATION_SYNCHRONIZE equ 1048576
StorageItemTypes_Folder equ 2
TH32CS_SNAPPROCESS equ 2
THREAD_PRIORITY_TIME_CRITICAL equ 15
TME_LEAVE equ 2
TOKEN_ADJUST_PRIVILEGES equ 32
TOKEN_QUERY equ 8
TYMED_HGLOBAL equ 1
TokenElevation equ 20
UIA_AutomationFocusChangedEventId equ 20005
UIA_AutomationIdPropertyId equ 30011
UIA_ButtonControlTypeId equ 50000
UIA_CheckBoxControlTypeId equ 50002
UIA_ControlTypePropertyId equ 30003
UIA_E_ELEMENTNOTAVAILABLE equ 2147746305
UIA_EditControlTypeId equ 50004
UIA_GroupControlTypeId equ 50026
UIA_HasKeyboardFocusPropertyId equ 30008
UIA_InvokePatternId equ 10000
UIA_IsContentElementPropertyId equ 30017
UIA_IsControlElementPropertyId equ 30016
UIA_IsEnabledPropertyId equ 30010
UIA_IsKeyboardFocusablePropertyId equ 30009
UIA_IsOffscreenPropertyId equ 30022
UIA_IsPasswordPropertyId equ 30019
UIA_NamePropertyId equ 30005
UIA_PaneControlTypeId equ 50033
UIA_RadioButtonControlTypeId equ 50013
UIA_RangeValuePatternId equ 10003
UIA_SelectionItemPatternId equ 10010
UIA_SliderControlTypeId equ 50015
UIA_TogglePatternId equ 10015
UIA_ValuePatternId equ 10002
UiaAppendRuntimeId equ 3
UiaRootObjectId equ -25
UserNotificationListenerAccessStatus_Allowed equ 1
VK_A equ 65
VK_BACK equ 8
VK_C equ 67
VK_CONTROL equ 17
VK_DELETE equ 46
VK_DOWN equ 40
VK_END equ 35
VK_ESCAPE equ 27
VK_HOME equ 36
VK_INSERT equ 45
VK_LCONTROL equ 162
VK_LEFT equ 37
VK_LMENU equ 164
VK_LSHIFT equ 160
VK_LWIN equ 91
VK_MENU equ 18
VK_NEXT equ 34
VK_P equ 80
VK_PRIOR equ 33
VK_RCONTROL equ 163
VK_RETURN equ 13
VK_RIGHT equ 39
VK_RMENU equ 165
VK_RSHIFT equ 161
VK_RWIN equ 92
VK_S equ 83
VK_SHIFT equ 16
VK_SNAPSHOT equ 44
VK_SPACE equ 32
VK_TAB equ 9
VK_UP equ 38
VK_V equ 86
VK_VOLUME_DOWN equ 174
VK_VOLUME_MUTE equ 173
VK_VOLUME_UP equ 175
VK_X equ 88
VT_LPWSTR equ 31
VT_UI4 equ 19
WH_KEYBOARD_LL equ 13
WICBitmapDitherTypeNone equ 0
WICBitmapEncoderNoCache equ 2
WICBitmapInterpolationModeFant equ 3
WICBitmapPaletteTypeCustom equ 0
WICDecodeMetadataCacheOnDemand equ 0
WINEVENT_OUTOFCONTEXT equ 0
WINEVENT_SKIPOWNPROCESS equ 2
WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY equ 4
WINHTTP_FLAG_SECURE equ 8388608
WINHTTP_INTERNET_SCHEME_HTTPS equ 2
WINHTTP_QUERY_FLAG_NUMBER equ 536870912
WINHTTP_QUERY_STATUS_CODE equ 19
WM_CLOSE equ 16
WM_CONTEXTMENU equ 123
WM_COPYDATA equ 74
WM_DESTROY equ 2
WM_KEYDOWN equ 256
WM_KEYUP equ 257
WM_LBUTTONDBLCLK equ 515
WM_LBUTTONDOWN equ 513
WM_LBUTTONUP equ 514
WM_MBUTTONDOWN equ 519
WM_MBUTTONUP equ 520
WM_MOUSEMOVE equ 512
WM_NULL equ 0
WM_QUIT equ 18
WM_RBUTTONDOWN equ 516
WM_RBUTTONUP equ 517
WM_SYSCOMMAND equ 274
WM_SYSKEYDOWN equ 260
WM_TIMER equ 275
WM_USER equ 1024
WPF_ASYNCWINDOWPLACEMENT equ 4
WPF_RESTORETOMAXIMIZED equ 2
WS_CAPTION equ 12582912
WS_CHILD equ 1073741824
WS_EX_APPWINDOW equ 262144
WS_EX_LAYERED equ 524288
WS_EX_NOACTIVATE equ 134217728
WS_EX_NOREDIRECTIONBITMAP equ 2097152
WS_EX_TOOLWINDOW equ 128
WS_EX_TOPMOST equ 8
WS_EX_TRANSPARENT equ 32
WS_MAXIMIZE equ 16777216
WS_POPUP equ 2147483648
dot11_BSS_type_any equ 3
eCommunications equ 2
eConsole equ 0
eMultimedia equ 1
eRender equ 0
wlan_connection_mode_profile equ 0
extern ApplicationActivationManager
extern BHID_DataObject
extern BHID_EnumItems
extern BHID_SFUIObject
extern CLSID_D2D1GaussianBlur
extern CLSID_D2D1Saturation
extern CLSID_DragDropHelper
extern CLSID_WICImagingFactory
extern CUIAutomation
extern DesktopWallpaper
extern FOLDERID_AppsFolder
extern FileOpenDialog
extern GUID_CONSOLE_DISPLAY_STATE
extern GUID_ContainerFormatPng
extern GUID_WICPixelFormat32bppBGRA
extern GUID_WICPixelFormat32bppPBGRA
extern IID_IAdaptiveNotificationText
extern IID_IApplicationActivationManager
extern IID_IAudioCaptureClient
extern IID_IAudioClient
extern IID_IAudioEndpointVolume
extern IID_IAudioSessionControl2
extern IID_IAudioSessionManager2
extern IID_IBluetoothDeviceStatics2
extern IID_IBluetoothLEDeviceStatics2
extern IID_ICompositionAnimation
extern IID_ICompositionDrawingSurfaceInterop
extern IID_ICompositionEffectSourceParameterFactory
extern IID_ICompositionGradientBrush
extern IID_ICompositionGradientBrush2
extern IID_ICompositionGraphicsDevice
extern IID_ICompositionGraphicsDeviceInterop
extern IID_ICompositionNineGridBrush
extern IID_ICompositionObject
extern IID_ICompositionPropertySet
extern IID_ICompositionRoundedRectangleGeometry
extern IID_ICompositionSpriteShape
extern IID_ICompositionSurface
extern IID_ICompositionSurfaceBrush
extern IID_ICompositionTarget
extern IID_ICompositor
extern IID_ICompositor2
extern IID_ICompositor3
extern IID_ICompositor4
extern IID_ICompositor5
extern IID_ICompositor6
extern IID_ICompositorDesktopInterop
extern IID_ICompositorInterop
extern IID_ICompositorWithRadialGradient
extern IID_IConnectionProfile
extern IID_IConnectionProfile2
extern IID_IContainerVisual
extern IID_ID2D1Device
extern IID_ID2D1DeviceContext
extern IID_ID2D1Factory
extern IID_ID2D1Factory1
extern IID_ID2D1GeometrySink
extern IID_ID2D1RenderTarget
extern IID_ID2D1StrokeStyle
extern IID_ID3D11Device
extern IID_IDCompositionDesktopDevice
extern IID_IDCompositionTarget
extern IID_IDCompositionVisual2
extern IID_IDWriteFactory
extern IID_IDWriteFontCollection
extern IID_IDWriteTextFormat
extern IID_IDWriteTextLayout
extern IID_IDWriteTypography
extern IID_IDXGIDevice
extern IID_IDXGIDevice3
extern IID_IDataObject
extern IID_IDataReaderFactory
extern IID_IDataWriterFactory
extern IID_IDeploymentResult
extern IID_IDesktopWallpaper
extern IID_IDeviceInformation
extern IID_IDeviceInformationStatics
extern IID_IDeviceInformationStatics2
extern IID_IDropTarget
extern IID_IDropTargetHelper
extern IID_IEnumShellItems
extern IID_IExtractIconW
extern IID_IFileOpenDialog
extern IID_IGlobalSystemMediaTransportControlsSession
extern IID_IGlobalSystemMediaTransportControlsSessionManager
extern IID_IGlobalSystemMediaTransportControlsSessionManagerStatics
extern IID_IGlobalSystemMediaTransportControlsSessionMediaProperties
extern IID_IIterable_String
extern IID_IIterator_String
extern IID_IReference_Boolean
extern IID_IReference_Single
extern IID_IReference_UInt8
extern IID_IVector_CompositionColorGradientStop
extern IID_IVector_CompositionShape
extern IID_TypedEventHandler_GlobalSystemMediaTransportControlsSessionManager_CurrentSessionChangedEventArgs
extern IID_TypedEventHandler_GlobalSystemMediaTransportControlsSessionManager_SessionsChangedEventArgs
extern IID_TypedEventHandler_GlobalSystemMediaTransportControlsSession_MediaPropertiesChangedEventArgs
extern IID_TypedEventHandler_GlobalSystemMediaTransportControlsSession_PlaybackInfoChangedEventArgs
extern IID_TypedEventHandler_GlobalSystemMediaTransportControlsSession_TimelinePropertiesChangedEventArgs
extern IID_TypedEventHandler_Radio_Object
extern IID_IInvokeProvider
extern IID_IKeyFrameAnimation
extern IID_IKeyFrameAnimation3
extern IID_IMMDevice
extern IID_IMMDeviceEnumerator
extern IID_INaturalMotionAnimation
extern IID_INetworkInformationStatics
extern IID_INotificationBinding
extern IID_IPackageManager
extern IID_IPersistFile
extern IID_IPropertyStore
extern IID_IPropertyValueStatics
extern IID_IQueryOptions
extern IID_IRadio
extern IID_IRadioStatics
extern IID_IRandomAccessStream
extern IID_IRandomAccessStreamReference
extern IID_IRandomAccessStreamReferenceStatics
extern IID_IRangeValueProvider
extern IID_IRawElementProviderFragment
extern IID_IRawElementProviderFragmentRoot
extern IID_IRawElementProviderSimple
extern IID_IScalarNaturalMotionAnimation
extern IID_ISelectionItemProvider
extern IID_IShapeVisual
extern IID_IShellItem
extern IID_IShellItem2
extern IID_IShellItemArray
extern IID_IShellItemImageFactory
extern IID_IShellLinkW
extern IID_ISimpleAudioVolume
extern IID_ISpriteVisual
extern IID_ISpriteVisual2
extern IID_IStorageFolderQueryOperations
extern IID_IStorageFolderStatics
extern IID_IStorageItem
extern IID_IToggleProvider
extern IID_IUIAutomation
extern IID_IUIAutomationElement
extern IID_IUIAutomationInvokePattern
extern IID_IUserNotification
extern IID_IUserNotificationListener
extern IID_IUserNotificationListenerStatics
extern IID_IValueProvider
extern IID_IVisual
extern IID_IVisualCollection
extern IID_IWICBitmapFrameEncode
extern IID_IWICBitmapSource
extern IID_IWICImagingFactory
extern MMDeviceEnumerator
extern ShellLink
extern IID_IAudioSessionEnumerator
extern IID_ICompositionEffectSourceParameter
extern IID_ICompositionColorGradientStopCollection
extern IID_ICompositionDrawingSurface
extern IID_ICompositionColorBrush
extern IID_ICubicBezierEasingFunction
extern IID_ICompositionEffectFactory
extern IID_IExpressionAnimation
extern IID_IInsetClip
extern IID_ILinearEasingFunction
extern IID_IScalarKeyFrameAnimation
extern IID_ICompositionBackdropBrush
extern IID_IDropShadow
extern IID_ICompositionMaskBrush
extern IID_IStepEasingFunction
extern IID_ICompositionColorGradientStop
extern IID_ICompositionLinearGradientBrush
extern IID_ISpringScalarNaturalMotionAnimation
extern IID_ICompositionPathGeometry
extern IID_ICompositionGeometricClip
extern IID_IDesktopWindowTarget
extern IID_ICompositionRadialGradientBrush
extern IID_ID2D1Bitmap1
extern IID_ID2D1BitmapBrush1
extern IID_ID2D1SolidColorBrush
extern IID_ID2D1GradientStopCollection1
extern IID_ID2D1LinearGradientBrush
extern IID_ID2D1RadialGradientBrush
extern IID_ID2D1RoundedRectangleGeometry
extern IID_ID2D1PathGeometry
extern IID_ID2D1PathGeometry1
extern IID_ID2D1StrokeStyle1
extern IID_ID2D1Bitmap
extern IID_ID2D1BitmapBrush
extern IID_ID2D1GradientStopCollection
extern IID_IDCompositionRectangleClip
extern IID_IDWriteInlineObject
extern IID_IDataReader
extern IID_IDataWriter
extern IID_IGlobalSystemMediaTransportControlsSessionTimelineProperties
extern IID_IGlobalSystemMediaTransportControlsSessionPlaybackInfo
extern IID_IAudioEndpointVolumeCallback
extern IID_ICompositionBrush
extern IID_ICompositionClip
extern IID_ICompositionEasingFunction
extern IID_ICompositionGeometry
extern IID_ICompositionShadow
extern IID_ICompositionShape
extern IID_IDropSource
extern IID_IGraphicsEffect
extern IID_IGraphicsEffectD2D1Interop
extern IID_IGraphicsEffectSource
extern IID_IMMNotificationClient
extern IID_IPropertyValue
extern IID_NetworkStatusChangedEventHandler
extern IID_IMMDeviceCollection
extern IID_IInputStream
extern IID_IOutputStream
extern IID_IStorageItemQueryResult
extern IID_IUIAutomationTreeWalker
extern IID_INotification
extern IID_IAppInfo
extern IID_IWICBitmapDecoder
extern IID_IWICBitmapEncoder
extern IID_IWICFormatConverter
extern IID_IWICBitmapScaler
extern IID_IWICStream
extern IID_IWICBitmap
extern IID_IAudioSessionControl
extern IID_ICompositionEffectBrush
extern IID_ICompositionPath
extern IID_IGlobalSystemMediaTransportControlsSessionPlaybackControls
extern IID_INotificationVisual
extern IID_IAppDisplayInfo
extern IID_IWICBitmapFrameDecode
extern IID_IWICBitmapLock
extern DEVPKEY_Device_FriendlyName
extern PKEY_AppUserModel_ID
extern PKEY_AudioEndpoint_FormFactor
extern PKEY_Link_Arguments
extern PKEY_Link_TargetParsingPath
IAdaptiveNotificationText.text equ 48
IApplicationActivationManager.activate_for_file equ 32
IAudioCaptureClient.release_buffer equ 32
IAudioCaptureClient.get_next_packet_size equ 40
IAudioClient.initialize equ 24
IAudioClient.start equ 80
IAudioClient.stop equ 88
IAudioClient.get_service equ 112
IAudioEndpointVolume.register_control_change_notify equ 24
IAudioEndpointVolume.unregister_control_change_notify equ 32
IAudioEndpointVolume.get_master_volume_level_scalar equ 72
IAudioEndpointVolume.get_mute equ 120
IAudioSessionControl2.get_state equ 24
IAudioSessionControl2.get_display_name equ 32
IAudioSessionControl2.get_process_id equ 112
IAudioSessionManager2.get_session_enumerator equ 40
IBluetoothDeviceStatics2.get_device_selector_from_pairing_state equ 48
IBluetoothLEDeviceStatics2.get_device_selector_from_pairing_state equ 48
ICompositionAnimation.set_reference_parameter equ 96
ICompositionAnimation.set_scalar_parameter equ 104
ICompositionDrawingSurfaceInterop.begin_draw equ 24
ICompositionDrawingSurfaceInterop.end_draw equ 32
ICompositionDrawingSurfaceInterop.resize equ 40
ICompositionDrawingSurfaceInterop.scroll equ 48
ICompositionEffectSourceParameterFactory.create equ 48
ICompositionGradientBrush.center_point equ 64
ICompositionGradientBrush.set_center_point equ 72
ICompositionGradientBrush.color_stops equ 80
ICompositionGradientBrush.offset equ 120
ICompositionGradientBrush.set_offset equ 128
ICompositionGradientBrush.scale equ 168
ICompositionGradientBrush2.set_mapping_mode equ 56
ICompositionGraphicsDevice.create_drawing_surface equ 48
ICompositionGraphicsDeviceInterop.set_rendering_device equ 32
ICompositionNineGridBrush.set_source equ 168
ICompositionNineGridBrush.set_insets equ 208
ICompositionObject.compositor equ 48
ICompositionObject.properties equ 64
ICompositionObject.start_animation equ 72
ICompositionObject.stop_animation equ 80
ICompositionPropertySet.insert_scalar equ 80
ICompositionRoundedRectangleGeometry.set_corner_radius equ 56
ICompositionRoundedRectangleGeometry.offset equ 64
ICompositionRoundedRectangleGeometry.set_offset equ 72
ICompositionRoundedRectangleGeometry.size equ 80
ICompositionRoundedRectangleGeometry.set_size equ 88
ICompositionSpriteShape.set_fill_brush equ 56
ICompositionSpriteShape.set_stroke_brush equ 104
ICompositionSpriteShape.set_stroke_thickness equ 224
ICompositionSurfaceBrush.set_horizontal_alignment_ratio equ 72
ICompositionSurfaceBrush.stretch equ 80
ICompositionSurfaceBrush.set_stretch equ 88
ICompositionSurfaceBrush.set_surface equ 104
ICompositionSurfaceBrush.set_vertical_alignment_ratio equ 120
ICompositionTarget.root equ 48
ICompositionTarget.set_root equ 56
ICompositor.create_color_brush_with_color equ 64
ICompositor.create_container_visual equ 72
ICompositor.create_cubic_bezier_easing_function equ 80
ICompositor.create_effect_factory equ 88
ICompositor.create_expression_animation_with_expression equ 112
ICompositor.create_inset_clip equ 120
ICompositor.create_linear_easing_function equ 136
ICompositor.create_property_set equ 144
ICompositor.create_scalar_key_frame_animation equ 160
ICompositor.create_sprite_visual equ 176
ICompositor.create_surface_brush equ 184
ICompositor2.create_backdrop_brush equ 64
ICompositor2.create_drop_shadow equ 80
ICompositor2.create_mask_brush equ 104
ICompositor2.create_nine_grid_brush equ 112
ICompositor2.create_step_easing_function_with_step_count equ 144
ICompositor3.create_host_backdrop_brush equ 48
ICompositor4.create_color_gradient_stop_with_offset_and_color equ 56
ICompositor4.create_linear_gradient_brush equ 64
ICompositor4.create_spring_scalar_animation equ 72
ICompositor5.create_path_geometry equ 128
ICompositor5.create_rounded_rectangle_geometry equ 160
ICompositor5.create_shape_visual equ 168
ICompositor5.create_sprite_shape_with_geometry equ 184
ICompositor6.create_geometric_clip_with_geometry equ 56
ICompositorDesktopInterop.create_desktop_window_target equ 24
ICompositorInterop.create_graphics_device equ 40
ICompositorWithRadialGradient.create_radial_gradient_brush equ 48
IConnectionProfile.profile_name equ 48
IConnectionProfile.get_network_connectivity_level equ 56
IConnectionProfile2.is_wlan_connection_profile equ 56
IConnectionProfile2.get_signal_bars equ 88
IContainerVisual.children equ 48
ID2D1Device.create_device_context equ 32
ID2D1Device.clear_resources equ 64
ID2D1DeviceContext.create_bitmap equ 456
ID2D1DeviceContext.create_bitmap_brush equ 528
ID2D1DeviceContext.create_solid_color_brush equ 64
ID2D1DeviceContext.create_gradient_stop_collection equ 512
ID2D1DeviceContext.create_linear_gradient_brush equ 80
ID2D1DeviceContext.create_radial_gradient_brush equ 88
ID2D1DeviceContext.draw_rounded_rectangle equ 144
ID2D1DeviceContext.fill_rounded_rectangle equ 152
ID2D1DeviceContext.draw_ellipse equ 160
ID2D1DeviceContext.fill_ellipse equ 168
ID2D1DeviceContext.draw_geometry equ 176
ID2D1DeviceContext.fill_geometry equ 184
ID2D1DeviceContext.draw_bitmap equ 680
ID2D1DeviceContext.draw_text equ 216
ID2D1DeviceContext.draw_text_layout equ 224
ID2D1DeviceContext.set_transform equ 240
ID2D1DeviceContext.set_text_antialias_mode equ 272
ID2D1DeviceContext.push_axis_aligned_clip equ 360
ID2D1DeviceContext.pop_axis_aligned_clip equ 368
ID2D1DeviceContext.clear equ 376
ID2D1DeviceContext.begin_draw equ 384
ID2D1DeviceContext.end_draw equ 392
ID2D1DeviceContext.set_dpi equ 408
ID2D1DeviceContext.get_size equ 424
ID2D1DeviceContext.set_target equ 592
ID2D1Factory.create_rounded_rectangle_geometry equ 48
ID2D1Factory.create_path_geometry equ 80
ID2D1Factory.create_stroke_style equ 88
ID2D1Factory1.create_rounded_rectangle_geometry equ 48
ID2D1Factory1.create_path_geometry equ 152
ID2D1Factory1.create_stroke_style equ 144
ID2D1Factory1.create_device equ 136
ID2D1GeometrySink.begin_figure equ 40
ID2D1GeometrySink.end_figure equ 64
ID2D1GeometrySink.close equ 72
ID2D1GeometrySink.add_line equ 80
ID2D1GeometrySink.add_bezier equ 88
ID2D1GeometrySink.add_arc equ 112
ID2D1RenderTarget.create_bitmap equ 32
ID2D1RenderTarget.create_bitmap_brush equ 56
ID2D1RenderTarget.create_solid_color_brush equ 64
ID2D1RenderTarget.create_gradient_stop_collection equ 72
ID2D1RenderTarget.create_linear_gradient_brush equ 80
ID2D1RenderTarget.create_radial_gradient_brush equ 88
ID2D1RenderTarget.draw_rounded_rectangle equ 144
ID2D1RenderTarget.fill_rounded_rectangle equ 152
ID2D1RenderTarget.draw_ellipse equ 160
ID2D1RenderTarget.fill_ellipse equ 168
ID2D1RenderTarget.draw_geometry equ 176
ID2D1RenderTarget.fill_geometry equ 184
ID2D1RenderTarget.draw_bitmap equ 208
ID2D1RenderTarget.draw_text equ 216
ID2D1RenderTarget.draw_text_layout equ 224
ID2D1RenderTarget.set_transform equ 240
ID2D1RenderTarget.set_text_antialias_mode equ 272
ID2D1RenderTarget.push_axis_aligned_clip equ 360
ID2D1RenderTarget.pop_axis_aligned_clip equ 368
ID2D1RenderTarget.clear equ 376
ID2D1RenderTarget.begin_draw equ 384
ID2D1RenderTarget.end_draw equ 392
ID2D1RenderTarget.set_dpi equ 408
ID2D1RenderTarget.get_size equ 424
ID3D11Device.get_device_removed_reason equ 312
IDCompositionDesktopDevice.commit equ 24
IDCompositionDesktopDevice.create_visual equ 48
IDCompositionDesktopDevice.create_rectangle_clip equ 176
IDCompositionDesktopDevice.create_target_for_hwnd equ 192
IDCompositionTarget.set_root equ 24
IDCompositionVisual2.set_transform equ 56
IDCompositionVisual2.set_transform2 equ 64
IDCompositionVisual2.set_clip equ 104
IDCompositionVisual2.add_visual equ 128
IDCompositionVisual2.remove_visual equ 136
IDWriteFactory.get_system_font_collection equ 24
IDWriteFactory.create_text_format equ 120
IDWriteFactory.create_typography equ 128
IDWriteFactory.create_text_layout equ 144
IDWriteFactory.create_ellipsis_trimming_sign equ 160
IDWriteFontCollection.find_family_name equ 40
IDWriteTextFormat.set_text_alignment equ 24
IDWriteTextFormat.set_paragraph_alignment equ 32
IDWriteTextFormat.set_word_wrapping equ 40
IDWriteTextFormat.set_trimming equ 72
IDWriteTextLayout.set_text_alignment equ 24
IDWriteTextLayout.set_paragraph_alignment equ 32
IDWriteTextLayout.set_word_wrapping equ 40
IDWriteTextLayout.set_trimming equ 72
IDWriteTextLayout.set_typography equ 320
IDWriteTextLayout.draw equ 464
IDWriteTextLayout.get_metrics equ 480
IDWriteTextLayout.hit_test_point equ 512
IDWriteTypography.add_font_feature equ 24
IDXGIDevice3.trim equ 136
IDataObject.set_data equ 56
IDataReaderFactory.create_data_reader equ 48
IDataWriterFactory.create_data_writer equ 48
IDeploymentResult.extended_error_code equ 64
IDesktopWallpaper.set_wallpaper equ 24
IDesktopWallpaper.get_wallpaper equ 32
IDesktopWallpaper.get_monitor_device_path_at equ 40
IDesktopWallpaper.get_monitor_device_path_count equ 48
IDesktopWallpaper.get_monitor_rect equ 56
IDesktopWallpaper.get_background_color equ 72
IDeviceInformation.id equ 48
IDeviceInformation.name equ 56
IDeviceInformation.properties equ 88
IDeviceInformation.update equ 96
IDeviceInformationStatics.find_all_async_aqs_filter_and_additional_properties equ 88
IDeviceInformationStatics2.find_all_async_with_kind_aqs_filter_and_additional_properties equ 64
IDropTarget.drag_enter equ 24
IDropTarget.drag_over equ 32
IDropTarget.drag_leave equ 40
IDropTargetHelper.drag_enter equ 24
IDropTargetHelper.drag_leave equ 32
IDropTargetHelper.drag_over equ 40
IDropTargetHelper.show equ 56
IEnumShellItems.next equ 24
IFileOpenDialog.show equ 24
IFileOpenDialog.get_result equ 160
IFileOpenDialog.close equ 184
IGlobalSystemMediaTransportControlsSession.source_app_user_model_id equ 48
IGlobalSystemMediaTransportControlsSession.try_get_media_properties_async equ 56
IGlobalSystemMediaTransportControlsSession.get_timeline_properties equ 64
IGlobalSystemMediaTransportControlsSession.get_playback_info equ 72
IGlobalSystemMediaTransportControlsSession.try_skip_next_async equ 128
IGlobalSystemMediaTransportControlsSession.try_skip_previous_async equ 136
IGlobalSystemMediaTransportControlsSession.try_toggle_play_pause_async equ 160
IGlobalSystemMediaTransportControlsSession.try_change_playback_position_async equ 192
IGlobalSystemMediaTransportControlsSession.timeline_properties_changed equ 200
IGlobalSystemMediaTransportControlsSession.remove_timeline_properties_changed equ 208
IGlobalSystemMediaTransportControlsSession.playback_info_changed equ 216
IGlobalSystemMediaTransportControlsSession.remove_playback_info_changed equ 224
IGlobalSystemMediaTransportControlsSession.media_properties_changed equ 232
IGlobalSystemMediaTransportControlsSession.remove_media_properties_changed equ 240
IGlobalSystemMediaTransportControlsSessionManager.get_current_session equ 48
IGlobalSystemMediaTransportControlsSessionManager.get_sessions equ 56
IGlobalSystemMediaTransportControlsSessionManager.current_session_changed equ 64
IGlobalSystemMediaTransportControlsSessionManager.remove_current_session_changed equ 72
IGlobalSystemMediaTransportControlsSessionManager.sessions_changed equ 80
IGlobalSystemMediaTransportControlsSessionManager.remove_sessions_changed equ 88
IGlobalSystemMediaTransportControlsSessionManagerStatics.request_async equ 48
IGlobalSystemMediaTransportControlsSessionMediaProperties.title equ 48
IGlobalSystemMediaTransportControlsSessionMediaProperties.artist equ 72
IGlobalSystemMediaTransportControlsSessionMediaProperties.thumbnail equ 120
IInvokeProvider.invoke equ 24
IKeyFrameAnimation.set_delay_time equ 56
IKeyFrameAnimation.duration equ 64
IKeyFrameAnimation.set_duration equ 72
IKeyFrameAnimation.set_iteration_behavior equ 88
IKeyFrameAnimation3.set_delay_behavior equ 56
IMMDevice.activate equ 24
IMMDevice.open_property_store equ 32
IMMDevice.get_id equ 40
IMMDevice.get_state equ 48
IMMDeviceEnumerator.enum_audio_endpoints equ 24
IMMDeviceEnumerator.get_default_audio_endpoint equ 32
IMMDeviceEnumerator.register_endpoint_notification_callback equ 48
IMMDeviceEnumerator.unregister_endpoint_notification_callback equ 56
INaturalMotionAnimation.set_delay_behavior equ 56
INaturalMotionAnimation.set_delay_time equ 72
INetworkInformationStatics.get_internet_connection_profile equ 56
INetworkInformationStatics.network_status_changed equ 96
INetworkInformationStatics.remove_network_status_changed equ 104
INotificationBinding.get_text_elements equ 88
IPackageManager.remove_package_async equ 64
IPersistFile.load equ 40
IPersistFile.save equ 48
IPropertyStore.get_count equ 24
IPropertyStore.get_value equ 40
IPropertyStore.set_value equ 48
IPropertyStore.commit equ 56
IPropertyValueStatics.create_u_int32 equ 88
IPropertyValueStatics.create_single equ 112
IQueryOptions.set_folder_depth equ 64
IQueryOptions.set_user_search_filter equ 96
IQueryOptions.set_indexer_option equ 128
IQueryOptions.sort_order equ 136
IRadio.set_state_async equ 48
IRadio.state_changed equ 56
IRadio.remove_state_changed equ 64
IRadio.state equ 72
IRadio.name equ 80
IRadio.kind equ 88
IRadioStatics.get_radios_async equ 48
IRadioStatics.request_access_async equ 72
IRandomAccessStream.size equ 48
IRandomAccessStream.set_size equ 56
IRandomAccessStream.get_input_stream_at equ 64
IRandomAccessStream.get_output_stream_at equ 72
IRandomAccessStream.position equ 80
IRandomAccessStreamReference.open_read_async equ 48
IRandomAccessStreamReferenceStatics.create_from_stream equ 64
IRangeValueProvider.set_value equ 24
IRangeValueProvider.value equ 32
IRangeValueProvider.maximum equ 48
IRangeValueProvider.minimum equ 56
IRangeValueProvider.large_change equ 64
IRangeValueProvider.small_change equ 72
IRawElementProviderFragment.bounding_rectangle equ 40
IRawElementProviderFragment.set_focus equ 56
IRawElementProviderFragment.fragment_root equ 64
IRawElementProviderFragmentRoot.element_provider_from_point equ 24
IRawElementProviderFragmentRoot.get_focus equ 32
IRawElementProviderSimple.provider_options equ 24
IRawElementProviderSimple.host_raw_element_provider equ 48
IScalarNaturalMotionAnimation.set_final_value equ 56
IScalarNaturalMotionAnimation.set_initial_value equ 72
IScalarNaturalMotionAnimation.set_initial_velocity equ 88
ISelectionItemProvider.select equ 24
ISelectionItemProvider.add_to_selection equ 32
ISelectionItemProvider.remove_from_selection equ 40
ISelectionItemProvider.is_selected equ 48
ISelectionItemProvider.selection_container equ 56
IShapeVisual.shapes equ 48
IShellItem.bind_to_handler equ 24
IShellItem.get_display_name equ 40
IShellItem2.bind_to_handler equ 24
IShellItem2.get_display_name equ 40
IShellItem2.update equ 96
IShellItem2.get_string equ 136
IShellItemArray.bind_to_handler equ 24
IShellItemArray.get_count equ 56
IShellItemImageFactory.get_image equ 24
IShellLinkW.set_description equ 56
IShellLinkW.set_arguments equ 88
IShellLinkW.set_path equ 160
ISimpleAudioVolume.get_master_volume equ 32
ISimpleAudioVolume.get_mute equ 48
ISpriteVisual.brush equ 48
ISpriteVisual.set_brush equ 56
ISpriteVisual2.set_shadow equ 56
IStorageFolderQueryOperations.create_item_query_with_options equ 112
IStorageFolderQueryOperations.get_items_async equ 152
IStorageFolderStatics.get_folder_from_path_async equ 48
IStorageItem.name equ 88
IStorageItem.path equ 96
IStorageItem.is_of_type equ 120
IToggleProvider.toggle equ 24
IToggleProvider.toggle_state equ 32
IUIAutomation.element_from_handle equ 48
IUIAutomation.raw_view_walker equ 128
IUIAutomationElement.set_focus equ 24
IUIAutomationElement.get_current_pattern equ 128
IUIAutomationElement.current_control_type equ 168
IUIAutomationInvokePattern.invoke equ 24
IUserNotification.notification equ 48
IUserNotification.app_info equ 56
IUserNotification.id equ 64
IUserNotification.creation_time equ 72
IUserNotificationListener.request_access_async equ 48
IUserNotificationListener.get_access_status equ 56
IUserNotificationListener.get_notifications_async equ 80
IUserNotificationListener.clear_notifications equ 96
IUserNotificationListener.remove_notification equ 104
IUserNotificationListenerStatics.current equ 48
IValueProvider.set_value equ 24
IValueProvider.value equ 32
IVisual.center_point equ 96
IVisual.set_center_point equ 104
IVisual.clip equ 112
IVisual.set_clip equ 120
IVisual.set_is_visible equ 152
IVisual.offset equ 160
IVisual.set_offset equ 168
IVisual.set_opacity equ 184
IVisual.parent equ 208
IVisual.scale equ 264
IVisual.size equ 280
IVisual.set_size equ 288
IVisualCollection.count equ 48
IVisualCollection.insert_above equ 56
IVisualCollection.insert_at_bottom equ 64
IVisualCollection.insert_at_top equ 72
IVisualCollection.remove equ 88
IWICBitmapFrameEncode.initialize equ 24
IWICBitmapFrameEncode.set_size equ 32
IWICBitmapFrameEncode.set_pixel_format equ 48
IWICBitmapFrameEncode.write_source equ 88
IWICBitmapFrameEncode.commit equ 96
IWICBitmapSource.get_size equ 24
IWICBitmapSource.copy_pixels equ 56
IWICImagingFactory.create_decoder_from_filename equ 24
IWICImagingFactory.create_decoder_from_stream equ 32
IWICImagingFactory.create_encoder equ 64
IWICImagingFactory.create_format_converter equ 80
IWICImagingFactory.create_bitmap_scaler equ 88
IWICImagingFactory.create_stream equ 112
IWICImagingFactory.create_bitmap equ 136
IWICImagingFactory.create_bitmap_from_memory equ 160
IAudioSessionEnumerator.get_count equ 24
IAudioSessionEnumerator.get_session equ 32
ICompositionEffectSourceParameter.name equ 48
ICompositionDrawingSurface.size equ 64
ICompositionColorBrush.color equ 48
ICompositionEffectFactory.create_brush equ 48
IScalarKeyFrameAnimation.insert_key_frame equ 48
IScalarKeyFrameAnimation.insert_key_frame_with_easing_function equ 56
IDropShadow.set_blur_radius equ 56
IDropShadow.color equ 64
IDropShadow.mask equ 80
IDropShadow.set_mask equ 88
IDropShadow.offset equ 96
IDropShadow.set_offset equ 104
IDropShadow.set_opacity equ 120
ICompositionMaskBrush.mask equ 48
ICompositionMaskBrush.set_mask equ 56
ICompositionMaskBrush.set_source equ 72
ICompositionColorGradientStop.color equ 48
ICompositionColorGradientStop.offset equ 64
ICompositionColorGradientStop.set_offset equ 72
ICompositionLinearGradientBrush.set_end_point equ 56
ICompositionLinearGradientBrush.set_start_point equ 72
ISpringScalarNaturalMotionAnimation.set_damping_ratio equ 56
ISpringScalarNaturalMotionAnimation.period equ 64
ISpringScalarNaturalMotionAnimation.set_period equ 72
ICompositionPathGeometry.path equ 48
ICompositionPathGeometry.set_path equ 56
ID2D1Bitmap1.get_size equ 32
ID2D1Bitmap1.copy_from_bitmap equ 64
ID2D1Bitmap1.map equ 112
ID2D1Bitmap1.unmap equ 120
ID2D1BitmapBrush1.set_opacity equ 32
ID2D1BitmapBrush1.set_transform equ 40
ID2D1SolidColorBrush.set_opacity equ 32
ID2D1SolidColorBrush.set_transform equ 40
ID2D1LinearGradientBrush.set_opacity equ 32
ID2D1LinearGradientBrush.set_transform equ 40
ID2D1LinearGradientBrush.set_start_point equ 64
ID2D1LinearGradientBrush.set_end_point equ 72
ID2D1RadialGradientBrush.set_opacity equ 32
ID2D1RadialGradientBrush.set_transform equ 40
ID2D1PathGeometry.open equ 136
ID2D1PathGeometry1.open equ 136
ID2D1Bitmap.get_size equ 32
ID2D1Bitmap.copy_from_bitmap equ 64
ID2D1BitmapBrush.set_opacity equ 32
ID2D1BitmapBrush.set_transform equ 40
IDCompositionRectangleClip.set_left2 equ 32
IDCompositionRectangleClip.set_top2 equ 48
IDCompositionRectangleClip.set_right2 equ 64
IDCompositionRectangleClip.set_bottom2 equ 80
IDCompositionRectangleClip.set_top_left_radius_x2 equ 96
IDCompositionRectangleClip.set_top_left_radius_y2 equ 112
IDCompositionRectangleClip.set_top_right_radius_x2 equ 128
IDCompositionRectangleClip.set_top_right_radius_y2 equ 144
IDCompositionRectangleClip.set_bottom_left_radius_x2 equ 160
IDCompositionRectangleClip.set_bottom_left_radius_y2 equ 176
IDCompositionRectangleClip.set_bottom_right_radius_x2 equ 192
IDCompositionRectangleClip.set_bottom_right_radius_y2 equ 208
IDWriteInlineObject.draw equ 24
IDWriteInlineObject.get_metrics equ 32
IDataReader.read_bytes equ 112
IDataReader.load_async equ 232
IDataWriter.write_bytes equ 96
IDataWriter.store_async equ 232
IGlobalSystemMediaTransportControlsSessionTimelineProperties.start_time equ 48
IGlobalSystemMediaTransportControlsSessionTimelineProperties.end_time equ 56
IGlobalSystemMediaTransportControlsSessionTimelineProperties.position equ 80
IGlobalSystemMediaTransportControlsSessionTimelineProperties.last_updated_time equ 88
IGlobalSystemMediaTransportControlsSessionPlaybackInfo.controls equ 48
IGlobalSystemMediaTransportControlsSessionPlaybackInfo.playback_status equ 56
ICompositionGeometry.trim_start equ 80
ICompositionShape.center_point equ 48
ICompositionShape.set_center_point equ 56
ICompositionShape.offset equ 64
ICompositionShape.set_offset equ 72
ICompositionShape.scale equ 112
IGraphicsEffect.name equ 48
IPropertyValue.get_string equ 152
IPropertyValue.get_guid equ 160
IPropertyValue.get_size equ 192
NetworkStatusChangedEventHandler.invoke equ 24
IMMDeviceCollection.get_count equ 24
IMMDeviceCollection.item equ 32
IStorageItemQueryResult.get_items_async equ 48
IUIAutomationTreeWalker.get_first_child_element equ 32
IUIAutomationTreeWalker.get_next_sibling_element equ 48
INotification.visual equ 64
IAppInfo.id equ 48
IAppInfo.app_user_model_id equ 56
IAppInfo.display_info equ 64
IWICBitmapDecoder.initialize equ 32
IWICBitmapDecoder.get_frame_count equ 96
IWICBitmapDecoder.get_frame equ 104
IWICBitmapEncoder.initialize equ 24
IWICBitmapEncoder.create_new_frame equ 80
IWICBitmapEncoder.commit equ 88
IWICFormatConverter.get_size equ 24
IWICFormatConverter.copy_pixels equ 56
IWICFormatConverter.initialize equ 64
IWICBitmapScaler.get_size equ 24
IWICBitmapScaler.copy_pixels equ 56
IWICBitmapScaler.initialize equ 64
IWICStream.read equ 24
IWICStream.write equ 32
IWICStream.set_size equ 48
IWICStream.commit equ 64
IWICStream.stat equ 96
IWICStream.initialize_from_filename equ 120
IWICBitmap.get_size equ 24
IWICBitmap.copy_pixels equ 56
IWICBitmap.lock equ 64
IAudioSessionControl.get_state equ 24
IAudioSessionControl.get_display_name equ 32
ICompositionEffectBrush.set_source_parameter equ 56
IGlobalSystemMediaTransportControlsSessionPlaybackControls.is_next_enabled equ 96
IGlobalSystemMediaTransportControlsSessionPlaybackControls.is_previous_enabled equ 104
IGlobalSystemMediaTransportControlsSessionPlaybackControls.is_playback_position_enabled equ 160
INotificationVisual.bindings equ 64
IAppDisplayInfo.display_name equ 48
IWICBitmapFrameDecode.get_size equ 24
IWICBitmapFrameDecode.copy_pixels equ 56
IWICBitmapLock.get_size equ 24
%endif
