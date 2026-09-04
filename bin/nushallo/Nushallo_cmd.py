import subprocess
import scriptcontext
import os
import rhinoscriptsyntax as rs
import re
import math
from os import system as System
#import System.Guid
import rhinoscript.utility as rhutil
import Rhino

'''def MeshSplit(input0, input1):
    id = rhutil.coerceguid(input1)
    if id: input1 = [id]
    mesh0 = rhutil.coercemesh(input0, True)
    meshes1 = [rhutil.coercemesh(id, True) for id in input1]
    if not mesh0 or not meshes1: raise ValueError("no meshes to work with")
    newmeshes = Rhino.Geometry.Mesh.Split(mesh0, meshes1)
    rc = []
    for mesh in newmeshes:
        id = scriptcontext.doc.Objects.AddMesh(mesh)
        if id!=System.Guid.Empty: rc.append(id)
    scriptcontext.doc.Views.Redraw()
    return rc '''

def write_pan(mesh_ID):
    #work_dir = os.getcwd()
    work_dir = "C:\\Program Files\\nushallo"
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
    path = os.getcwd()
    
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
    
def import_results(search_string):
    folder = os.getcwd()
    file_path_tec = os.path.join(folder, "OUT_TEC", "sh2tec.dat")
    vertices = []
    faces = []
    N = 0
    E = 0
    start_line = 0
    
    with open(file_path_tec, 'r') as file:
        lines = file.readlines()
        for idx, line in enumerate(lines):
            if search_string in line:
                start_line = idx
                break

        if start_line == 0:
            return
        line_with_water_08 = lines[start_line].strip()
        n_match = re.search(r'N=\s*(\d+)', line_with_water_08)
        e_match = re.search(r'E=\s*(\d+)', line_with_water_08)
            
        if n_match:
            N = int(n_match.group(1))
        if e_match:
            E = int(e_match.group(1))
                    
        for line in lines[start_line + 1:start_line + 1 + N]:
            values = list(map(float, line.split()))
            if len(values) >= 3:
                vertex = ((values[0], values[1], values[2]))
                vertices.append(vertex)

        for line in lines[start_line + 1 + N:start_line + 1 + N + E]:
            values = list(map(int, line.split()))
            if len(values) == 4:
                # correct vertex indices starting at 1 in at file
                face = (values[0]-1, values[1]-1, values[2]-1, values[3]-1)
                faces.append(face)

    result_mesh = rs.AddMesh(vertices,faces)
    return result_mesh

'''def create_wave_colors(wave_mesh):
    number_z = 15
    range_z = 3
    step = range_z / (number_z-1)
    z_values = []
    grayscale = 230
    for i in range(0,number_z):
        z_values.append(range_z/2-i*step)
    cut_planes = []
    for z in z_values:
        points = [(-400,-10,z),(-400,200,z),(200,200,z),(200,-10,z)]
        face = [(0,1,2,3)]
        cut_planes.append(rs.AddMesh(points, face))
    results = MeshSplit(wave_mesh, cut_planes)
    for mesh in results:
        rs.ObjectLayer(mesh, wave_colored_layer)
        height = rs.MeshAreaCentroid(mesh)[2]
        color = (100,100,100)
        if height > 0:
            value = 2*height/range_z
            value = 1 if value > 1 else value
            color = (grayscale+(255-grayscale)*value, grayscale-grayscale*value, grayscale-grayscale*value)
        else:
            value = -2*height/range_z
            value = 1 if value > 1 else value
            color = (grayscale-grayscale*value, grayscale-grayscale*value, grayscale+(255-grayscale)*value)
        rs.ObjectColor(mesh,color) 
    rs.DeleteObjects(cut_planes)'''

    

#-----------------------------------------------------------------------------------------------------------
rs.EnableRedraw(False)
# select mesh, 32 filters for mesh only
meshID = rs.GetObject("Select panel mesh...", 32)
write_pan(meshID)
#run_nushallo()
#result_layer = rs.AddLayer("Nushallo Results")
#wave_layer = rs.AddLayer("Waves", (0,70,209), False, False, result_layer)
#wave_colored_layer = rs.AddLayer("Waves_colored", (0,100,150), True, False, result_layer)

#waves = import_results('ZONE T="water_08"')
#rs.ObjectLayer(waves, wave_layer)
#create_wave_colors(waves)
#hull = import_results('ZONE T="dry_hull08"')
rs.EnableRedraw(True)