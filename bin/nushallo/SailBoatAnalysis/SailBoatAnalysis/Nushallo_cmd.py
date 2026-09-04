# -*- coding: utf-8 -*-
import subprocess
import os
import rhinoscriptsyntax as rs
import re
import math

def write_pan(mesh_ID):
    work_dir = rs.WorkingFolder()
    pan_dir = os.path.join(work_dir, "hull.pan")
    
    mesh_points = rs.MeshVertices(mesh_ID)
    num_points = len(mesh_points)

    mesh_faces = rs.MeshFaceVertices(mesh_ID)
    num_faces = len(mesh_faces)

    with open(pan_dir, 'w') as f:
        f.write("{}\n".format(num_points))
        for idx, point in enumerate(mesh_points, start=1):
            rounded_point = (round(point[0], 3), round(point[1], 3), round(point[2], 3))
            f.write("{}\t{}\t{}\t{}\n".format(rounded_point[0], rounded_point[1], rounded_point[2], idx))
        f.write("{}\n".format(num_faces))
        for face_idx, face in enumerate(mesh_faces, start=1):
            f.write("{}\t ".format(len(face)) + "\t ".join(str(i + 1) for i in face) + "\t {}\n\n".format(face_idx))

    print("successfully wrote hull.pan file to ".format(pan_dir))

def run_nushallo():
    path = rs.WorkingFolder()
    
    result = subprocess.Popen(
        ['C:/Program Files (x86)/nushallo/bin/NUSHALLO.exe'],
        cwd=path,
        shell=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        universal_newlines=True)
    stdout, stderr = result.communicate()
    print("Standardausgabe von NUSHALLO:")
    print(stdout)
    print("Fehlerausgabe von NUSHALLO:")
    print(stderr)
    
def import_waves():
    folder = rs.WorkingFolder()
    file_path_tec = os.path.join(folder, "OUT_TEC", "sh2tec.dat")
    points = []
    elements = []
    reading_points = False
    reading_elements = False
    N = 0
    E = 0
    start_line = 0
    
    with open(file_path_tec, 'r') as file:
        lines = file.readlines()
        for idx, line in enumerate(lines):
            if 'ZONE T="' in line:
                start_line = idx
                break
        if start_line == 0:
            print('Zone "water_08" nicht gefunden.')
            return
        else:
            line_with_water_08 = lines[start_line].strip()
            n_match = re.search(r'N=\s*(\d+)', line_with_water_08)
            e_match = re.search(r'E=\s*(\d+)', line_with_water_08)
            
            if n_match:
                N = int(n_match.group(1))
                print("Anzahl der Punkte (N):", N)
            if e_match:
                E = int(e_match.group(1))
                print("Anzahl der Flächen (E):", E)
                
                
            for line in lines[start_line + 1:start_line + 1 + N]:
                try:
                    values = list(map(float, line.split()))
                    if len(values) >= 3:
                        points.append(values[:3])
                except ValueError:
                    pass

            for line in lines[start_line + 1 + N:start_line + 1 + N + E]:
                try:
                    values = list(map(int, line.split()))
                    if len(values) == 4:
                        elements.append([v-1 for v in values])
                except ValueError:
                    pass

    if points and elements:
        wave_layer = rs.AddLayer("Wave")
        surface_objects = []
        for element in elements:
            pts = [points[i] for i in element]
            surface = rs.AddSrfPt(pts)
            if surface:
                rs.ObjectLayer(surface, "Wave")
                surface_objects.append(surface)
        if surface_objects:
            joined_surface = rs.JoinSurfaces(surface_objects, delete_input=True)
            if joined_surface:
                rs.ObjectLayer(joined_surface, wave_layer)
                print("{} Flächen wurden zu einer zusammengefügt.".format(len(surface_objects)))
            else:
                print("Keine Flächen zum Zusammenfügen gefunden.")
        print("Eine große Fläche im Layer 'Wave' wurde erstellt.")
        return surface_objects, joined_surface
    else:
        print("Es wurden keine gültigen Punkte oder Flächen gefunden.")
        return None, None
    


# select mesh, 32 filters for mesh only
#meshID = rs.GetObject("Select panel mesh...", 32)
#write_pan(meshID)
#run_nushallo()
import_waves()