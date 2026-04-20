var svg = d3.select("svg"),
    svgGroup = svg.append("g");

// Create the renderer
var render = new dagreD3.render();
var initialScale = 0.75;
var old_graph_string = "";

function json(filename){
    const xmlhttp = new XMLHttpRequest();
    let obj = null;
    xmlhttp.onload = function() {
        obj = this.responseText;
    };
    xmlhttp.open("GET", filename, false);
    xmlhttp.send();
    return obj;
}

function update_graph_if_required(){
    const new_graph_string = json("./dag-string/");
    if (new_graph_string != old_graph_string){
        const edges = JSON.parse(new_graph_string);
        g = new dagreD3.graphlib.Graph().setGraph({});
        g.graph().rankDir = "LR";

        for(let i = 0; i<edges.length; i++){
            const edge = edges[i];
            g.setNode(edge.from.id, {
                label: edge.from.label,
                style: edge.from.style,
                shape: edge.from.shape
            });
            g.setNode(edge.to.id, {
                label: edge.to.label,
                style: edge.to.style,
                shape: edge.to.shape
            });
            g.setEdge(edge.from.id, edge.to.id, {});
        }

        // Run the renderer. This is what draws the final graph.
        render(svgGroup, g);

        // Center the graph
        const xCenterOffset = (svg.attr("width") - g.graph().width) / 2;
        svgGroup.attr("transform", "translate(" + xCenterOffset + ", 20)");
        svg.attr("height", g.graph().height + 40);

        old_graph_string = new_graph_string;

    }
}

setInterval(update_graph_if_required, 500);
update_graph_if_required();
