// Map coordinates are independent of the editor's zoom and the export resolution.
const W = 1400,
  H = 1050;
const symbols = [
  'Castle',
  'Village',
  'Tower',
  'Ruins',
  'Mountain range',
  'Peak',
  'Hills',
  'Cave',
  'Pine grove',
  'Pine',
  'Woodland',
  'Old oak',
  'Ship',
  'Lighthouse',
  'Bridge',
  'Windmill',
];
const categories = {
  'All symbols': [0, 1, 2, 4, 8, 10, 3, 5, 7, 12, 13, 15, 6, 9, 11, 14],
  Settlements: [0, 1, 2, 3, 13, 14, 15],
  Terrain: [4, 5, 6, 7],
  Trees: [8, 9, 10, 11],
  Maritime: [12, 13],
};
const layers = {
  labels: ['type', 'Labels'],
  symbols: ['castle', 'Symbols'],
  paths: ['route', 'Paths'],
  rivers: ['waves', 'Rivers'],
  land: ['mountain-snow', 'Land'],
};
function randomSource(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) | 0;
    return (seed >>> 0) / 4294967296;
  };
}
function blankMap(name) {
  return { version: 1, name, terrain: [], items: [], hidden: [], compass: true };
}

function exampleMap() {
  const doc = blankMap('The Elden Isles');
  const rand = randomSource(345);
  function island(points, erase = false) {
    doc.terrain.push({ points, erase, seed: Math.floor(100000 * rand()), size: 0 });
  }
  island([
    201, 486, 222, 440, 277, 425, 250, 379, 317, 364, 351, 286, 333, 235, 420, 274, 470, 209, 531, 183, 519,
    134, 600, 159, 667, 95, 720, 113, 711, 162, 781, 135, 834, 188, 890, 175, 874, 228, 954, 267, 992, 221,
    1099, 252, 1068, 333, 1149, 374, 1128, 443, 1049, 428, 1016, 492, 1070, 536, 1162, 532, 1244, 585, 1197,
    633, 1137, 621, 1091, 692, 1046, 702, 1012, 775, 927, 808, 948, 876, 867, 923, 811, 869, 743, 874, 691,
    806, 618, 780, 592, 712, 531, 732, 501, 682, 442, 664, 397, 701, 297, 659, 333, 611, 274, 581, 293, 541,
    233, 552, 268, 488,
  ]);
  island([135, 218, 173, 166, 247, 184, 234, 226, 267, 263, 212, 300, 158, 282, 179, 250]);
  island([91, 288, 109, 252, 138, 264, 141, 304, 113, 327]);
  island([
    359, 799, 402, 756, 460, 790, 524, 763, 510, 832, 548, 871, 471, 910, 434, 875, 367, 873, 317, 834,
  ]);
  island([239, 794, 283, 774, 298, 822, 268, 846, 218, 821]);
  island([1184, 284, 1227, 253, 1298, 301, 1252, 340, 1269, 386, 1211, 401, 1205, 337]);
  island([1131, 720, 1197, 681, 1225, 718, 1169, 770, 1110, 751]);
  island([780, 405, 809, 372, 837, 400, 819, 435, 837, 467, 797, 481, 788, 444, 755, 448], true);
  for (const [cx, cy, spread] of [
    [271, 317, 78],
    [501, 122, 60],
    [168, 513, 67],
    [366, 920, 84],
    [595, 854, 60],
    [1042, 822, 64],
    [1270, 470, 63],
    [1123, 206, 74],
    [694, 924, 63],
    [1295, 612, 52],
  ]) {
    for (let i = 0; i < 9; i++) {
      const x = cx + (rand() - 0.5) * spread * 2,
        y = cy + (rand() - 0.5) * spread * 1.4,
        r = rand() ** 3 * 10 + 1;
      const p = [];
      for (let j = 0; j < 6; j++) {
        p.push(x + Math.cos(j * 1.047) * r * (0.6 + rand()), y + Math.sin(j * 1.047) * r * (0.6 + rand()));
      }
      island(p);
    }
  }
  function line(layer, points, size, style) {
    doc.items.push({ layer, points, size, style });
  }
  line(
    'rivers',
    [
      605, 273, 604, 315, 631, 348, 619, 386, 589, 413, 599, 451, 558, 498, 573, 530, 522, 556, 501, 597, 457,
      614, 430, 648, 370, 661, 350, 682,
    ],
    5,
    'river',
  );
  line('rivers', [443, 370, 465, 408, 513, 427, 537, 462, 568, 466, 574, 487], 3, 'river');
  line('rivers', [738, 255, 726, 300, 756, 324, 770, 361, 787, 382, 791, 414], 4, 'river');
  line(
    'rivers',
    [805, 443, 837, 490, 829, 530, 888, 577, 935, 587, 963, 621, 1023, 630, 1055, 664, 1104, 656],
    5,
    'river',
  );
  line(
    'rivers',
    [735, 868, 741, 856, 746, 799, 714, 776, 732, 725, 745, 677, 795, 637, 813, 591, 849, 548],
    3,
    'river',
  );
  line(
    'paths',
    [
      360, 582, 387, 549, 430, 555, 455, 519, 506, 513, 551, 536, 597, 516, 640, 523, 684, 491, 744, 484, 773,
      498, 833, 490, 890, 453, 931, 409, 985, 354,
    ],
    3,
    'road',
  );
  line(
    'paths',
    [688, 491, 653, 568, 668, 619, 648, 675, 702, 685, 727, 699, 794, 678, 835, 699, 862, 746],
    3,
    'road',
  );
  line('paths', [845, 740, 919, 697, 941, 715, 984, 703, 1021, 661, 1075, 629, 1143, 583], 3, 'road');
  function stamp(id, x, y, size, name = '', note = '') {
    doc.items.push({ layer: 'symbols', id, x, y, size, name, note });
  }
  function grove(x, y, rx, ry, n, id = 8, scale = 1) {
    const trees = [];
    for (let i = 0; i < n; i++) {
      const a = rand() * 6.28,
        d = Math.sqrt(rand());
      const tx = x + Math.cos(a) * d * rx,
        ty = y + Math.sin(a) * d * ry;
      trees.push([rand() < 0.18 && id === 8 ? 9 : id, tx, ty, (23 + rand() * 22) * scale]);
    }
    trees.sort((a, b) => a[2] - b[2]).forEach((t) => stamp(...t));
  }
  grove(408, 382, 87, 55, 44);
  grove(386, 449, 64, 30, 21);
  grove(512, 349, 61, 37, 23, 8, 0.86);
  grove(526, 635, 55, 33, 17, 10);
  grove(938, 497, 70, 44, 31, 10);
  grove(978, 542, 48, 46, 14, 10);
  grove(919, 351, 44, 50, 26, 8, 0.84);
  grove(795, 770, 41, 46, 23);
  grove(901, 787, 30, 19, 7, 8, 0.86);
  grove(483, 801, 29, 13, 8, 8, 0.8);
  grove(201, 253, 27, 17, 10, 8, 0.74);
  grove(1041, 367, 38, 20, 15, 8, 0.75);
  for (const [x, y, s] of [
    [618, 228, 95],
    [709, 226, 116],
    [543, 262, 103],
    [782, 239, 75],
    [487, 286, 79],
    [603, 278, 111],
    [684, 252, 163],
    [827, 274, 102],
    [749, 280, 85],
    [443, 315, 68],
    [529, 314, 76],
    [867, 300, 61],
    [654, 312, 55],
    [628, 716, 77],
    [663, 741, 97],
    [689, 778, 80],
    [384, 820, 52],
    [1225, 318, 61],
    [194, 203, 64],
    [1036, 574, 60],
    [1073, 594, 73],
  ]) {
    stamp(s > 95 ? 4 : 5, x, y, s);
  }
  for (const [x, y] of [
    [545, 405],
    [713, 352],
    [626, 597],
    [751, 552],
    [451, 470],
    [922, 662],
    [1064, 410],
    [823, 836],
    [1040, 306],
    [595, 678],
    [1000, 676],
    [363, 631],
  ])
    stamp(6, x, y, 44);
  stamp(14, 563, 532, 45);
  stamp(14, 834, 490, 38);
  stamp(15, 486, 491, 46);
  stamp(11, 721, 599, 68, 'The Elder Oak', 'Each spring a new name appears in the bark.');
  stamp(3, 430, 818, 54, 'Greywatch', 'Only the western gate survived the winter storms.');
  stamp(13, 1176, 583, 58, 'Eastlight', 'A blue flame marks the way through the shoals.');
  stamp(2, 985, 330, 79, 'Highspire', 'Keepers of the observatory chart the tides by starlight.');
  stamp(1, 364, 563, 87, 'Westhaven', 'Salt merchants sail from here to Greywatch at dawn.');
  stamp(1, 865, 726, 78, 'Alderwick', 'A river market famed for its willow boats.');
  stamp(0, 685, 461, 113, 'Eldermere', 'The crown city sits at the meeting of the three old roads.');
  stamp(12, 173, 699, 94);
  stamp(12, 1194, 177, 74);
  function label(name, x, y, size, style, angle = 0) {
    doc.items.push({ layer: 'labels', name, note: '', x, y, size, style, angle });
  }
  label('Frostpeak Range', 678, 167, 23, 'region', -5);
  label('Thornwood', 413, 424, 23, 'italic', -9);
  label('Briarwood', 945, 520, 24, 'italic', 13);
  label('The Azure Sea', 245, 130, 29, 'sea', -10);
  label('Whispering Strait', 364, 730, 22, 'sea', 6);
  label('Shatter Sound', 1220, 436, 19, 'sea', -10);
  return doc;
}
