(defpackage :dag-plot
  (:use :cl)
  (:export #:plot
           #:ensure-dag-plot-server
           #:*dag-plot-server*

           #:define-plottable-dag
           #:node-id
           #:node-label
           #:node-children
           #:node-color))

(in-package :dag-plot)

(defgeneric node-id (node))
(defgeneric node-label (node))
(defgeneric node-children (node))
(defgeneric node-color (node))

(defun make-defmethod-form (name class object-symbol function-form)
  `(defmethod ,name
       ,@(cond ((symbolp function-form)
                `(((,object-symbol ,class))
                  (,function-form ,object-symbol)))
               ((and (listp function-form)
                     (eq 'function (first function-form))
                     (null (cddr function-form)))
                `(((,object-symbol ,class))
                  (funcall ,function-form ,object-symbol)))
               ((and (listp function-form)
                     (eq 'lambda (first function-form))
                     (and (listp (second function-form))
                          (null (cdr (second function-form)))))
                `(((,(car (second function-form)) ,class))
                  ,@(nthcdr 2 function-form)))
               (t
                (error "Malformed function form ~S" function-form)))))

(defmacro define-plottable-dag (class-name &key id label children color)
  (assert (and id label children))
  (let ((object (gensym "OBJECT")))
    `(progn
       ,(make-defmethod-form 'node-id class-name object id)
       ,(make-defmethod-form 'node-label class-name object label)
       ,(make-defmethod-form 'node-children class-name object children)
       ,(make-defmethod-form 'node-color class-name object color))))

(defvar *root-or-leaf* :root)
(declaim (type (member :root :leaf) *root-or-leaf*))

(defun format-node (node-id node-label node-color
                    children-ids children-labels children-colors)
  (mapcar (lambda (child-id child-label child-color)
            (let ((node1 (alexandria:plist-hash-table
                          (list "id" node-id
                                "label" node-label
                                "shape" "circle"
                                "style" (format nil "fill: ~a" node-color))))
                  (node2 (alexandria:plist-hash-table
                          (list "id" child-id
                                "label" child-label
                                "shape" "circle"
                                "style" (format nil "fill: ~a" child-color)))))
              (alexandria:plist-hash-table
               (ecase *root-or-leaf*
                 (:root (list "from" node1 "to" node2))
                 (:leaf (list "from" node2 "to" node1))))))
          children-ids children-labels children-colors))

(defun format-dag (root id-function label-function
                   color-function children-function)
  (let* ((id (funcall id-function root))
         (label (funcall label-function root))
         (color (funcall color-function root))
         (children (funcall children-function root))
         (children-labels (mapcar label-function children))
         (children-ids (mapcar id-function children))
         (children-colors (mapcar color-function children)))
    (nconc (format-node id label color children-ids children-labels children-colors)
           (alexandria:mappend (lambda (node)
                                 (format-dag node
                                             id-function
                                             label-function
                                             color-function
                                             children-function))
                               children))))

(defvar *dag-string* "")

(defvar *dag-plot-server*)

(defconstant +dag-plot-default-port+ 34987)
(alexandria:define-constant +dag-plot-default-address+ "localhost"
  :test #'string=)

(defun ensure-dag-plot-server (port address)
  (when (boundp '*dag-plot-server*)
    (let ((old-port (hunchentoot:acceptor-port *dag-plot-server*))
          (old-address (hunchentoot:acceptor-address *dag-plot-server*)))
      (when (not (and (= port old-port)
                      (string= address old-address)))
        (format t "~%Stopping old *dag-plot-server* at ~A:~A..." old-address port)
        (hunchentoot:stop *dag-plot-server*)
        (format t "Done~%")
        (force-output))))
  (when (not (boundp '*dag-plot-server*))
    (setf *dag-plot-server*
          (make-instance 'hunchentoot:easy-acceptor
                         :document-root (namestring
                                         (asdf:component-pathname
                                          (asdf:find-system "dag-plot")))
                         :name "dag-plot"
                         :access-log-destination nil
                         :address address
                         :port port))
    (setf (hunchentoot:acceptor-access-log-destination *dag-plot-server*) nil)
    (hunchentoot:start *dag-plot-server*)
    (format t "Started *dag-plot-server*. It is available at~%  http://~a:~a"
            address port)))

(let ((page-cache (make-hash-table :test #'equal)))
  (defun cache (page)
    (alexandria:ensure-gethash
     page
     page-cache
     (alexandria:read-file-into-string
      (merge-pathnames page (asdf:component-pathname (asdf:find-system "dag-plot")))))))

(hunchentoot:define-easy-handler (root :uri "/") ()
  (cache "index.html"))

(hunchentoot:define-easy-handler (index.html :uri "/index.html") ()
  (cache "index.html"))

(hunchentoot:define-easy-handler (index.css :uri "/index.css") ()
  (cache "index.css"))

(hunchentoot:define-easy-handler (index.js :uri "/index.js") ()
  (cache "index.js"))

(hunchentoot:define-easy-handler (dag-string-handler :uri "/dag-string/") ()
  (setf (hunchentoot:content-type*) "text/json")
  *dag-string*)

(defun plot (objects root-or-leaf &key
                                    (id-function #'node-id)
                                    (label-function #'node-label)
                                    (children-function #'node-children)
                                    (color-function #'node-color)
                                    (port +dag-plot-default-port+)
                                    (address +dag-plot-default-address+))
  "OBJECTS is a list of the roots of the dag; the dag is assumed to be connected. Create a PR to remove this assumption."
  (let ((*root-or-leaf* root-or-leaf))
    (setf *dag-string*
          (shasht:write-json
           (alexandria:mappend (lambda (root)
                                 (format-dag root
                                             id-function
                                             label-function
                                             color-function
                                             children-function))
                               objects)
           nil)))
  (ensure-dag-plot-server port address))

(cache "index.html")
(cache "index.js")
(cache "index.css")

;; (plot (pl-theorem-prover:tableaux-nodes
;;        (nth-value 1
;;                   (pl-theorem-prover:prove* (or c (and a (not c)))
;;                                             a
;;                                             e))))

;; (plot (pl-theorem-prover:tableaux-nodes
;;        (nth-value 1
;;                   (pl-theorem-prover:prove* (and a c) (not a)))))

;; (plot (pl-theorem-prover:tableaux-nodes
;;        (nth-value 1
;;                   (pl-theorem-prover:prove* (and a c) a))))
